import asyncio
import json
from datetime import datetime
from fastapi import APIRouter, Depends, HTTPException
from fastapi.responses import StreamingResponse
from sqlalchemy.orm import Session
from pydantic import BaseModel

from database import get_db, SessionLocal
from models.models import User, Department, Query, Response, Document, ChatSession, ChatMessage
from auth.dependencies import get_current_user
from services.hybrid_retriever import hybrid_search, hybrid_search_with_metadata
from services.chromadb_service import get_document_chunks
from services.llm_service import generate_answer, generate_answer_stream
from services.injection_detector import calculate_risk_score, is_blocked
from services.hallucination_detector import score_faithfulness
from services.alert_service import log_blocked_attempt
from services.embedding_service import generate_single_embedding
from services.query_cache import get_cached, set_cached
from services.reranker import rerank

router = APIRouter()


def _retrieve_across_departments(
    departments: list,
    query_text: str,
    query_embedding: list[float],
    top_k: int = 4,
) -> list[dict]:
    """
    Retrieve candidate chunks from departments, then globally rank by RRF score.
    Fetches top_k candidates per department so that multi-chunk documents
    (e.g., HR policy) have all relevant sections represented.
    """
    all_chunks: list[dict] = []
    for dept in departments:
        dept_chunks = hybrid_search_with_metadata(
            query_text=query_text,
            collection_name=dept.collection_name,
            top_k=4,                          # retrieve top 4 from each department
            query_embedding=query_embedding,  # pre-computed — no repeat embed
        )
        all_chunks.extend(dept_chunks)

    # Global ranking: sort ALL candidates by their RRF score, take top_k
    all_chunks.sort(key=lambda c: c.get("rrf_score", 0.0), reverse=True)

    # Deduplicate by content (in case same chunk appears in multiple depts)
    seen_texts: set[str] = set()
    unique: list[dict] = []
    for chunk in all_chunks:
        norm_key = " ".join(chunk["text"].strip().lower().split()[:25])
        if norm_key not in seen_texts:
            seen_texts.add(norm_key)
            unique.append(chunk)
            if len(unique) >= top_k:
                break
    return unique


def _deduplicate_chunks(chunks: list[dict], max_k: int = 3) -> list[dict]:
    """Ensure no duplicate chunk texts are included in citations or context."""
    deduped = []
    seen = set()
    for c in chunks:
        key = " ".join(c["text"].strip().lower().split()[:25])
        if key not in seen:
            seen.add(key)
            deduped.append(c)
            if len(deduped) >= max_k:
                break
    return deduped


async def _retrieve_scoped_chunks(
    doc_id: int | None,
    current_user: User,
    query_text: str,
    query_embedding: list[float],
    db: Session,
) -> list[dict]:
    """
    Retrieve chunks scoped to either:
    1. A single targeted document (if doc_id provided, enforcing tenant/dept isolation).
    2. RBAC-scoped knowledge base (admin: across company depts; owner: across all depts; employee: own dept).
    """
    role_str = getattr(current_user.role, "value", str(current_user.role))

    if doc_id:
        target_doc = db.query(Document).filter(Document.doc_id == doc_id).first()
        if not target_doc:
            raise HTTPException(status_code=404, detail="Target document not found")

        # RBAC verification
        if role_str == "owner":
            pass
        elif role_str == "admin":
            if current_user.dept_id is not None:
                if target_doc.dept_id != current_user.dept_id:
                    raise HTTPException(status_code=403, detail="Forbidden: Document is outside your department")
            elif (
                target_doc.department
                and current_user.company_id is not None
                and target_doc.department.company_id != current_user.company_id
            ):
                raise HTTPException(status_code=403, detail="Forbidden: Document belongs to another company")
        else:
            if target_doc.dept_id != current_user.dept_id:
                raise HTTPException(status_code=403, detail="Forbidden: Document is outside your department")

        target_collection = target_doc.department.collection_name if target_doc.department else "general"
        _col, _qt, _qe, _did = target_collection, query_text, query_embedding, doc_id
        chunks = await asyncio.to_thread(
            lambda: hybrid_search_with_metadata(
                collection_name=_col,
                query_text=_qt,
                top_k=5,
                query_embedding=_qe,
                where={"doc_id": _did},
            )
        )
        return _deduplicate_chunks(chunks, max_k=3)

    if role_str == "admin" and current_user.dept_id is None:
        departments_q = db.query(Department)
        if current_user.company_id is not None:
            departments_q = departments_q.filter(Department.company_id == current_user.company_id)
        departments = departments_q.all()
        return await asyncio.to_thread(_retrieve_across_departments, departments, query_text, query_embedding, 4)
    elif role_str == "owner":
        departments = db.query(Department).all()
        return await asyncio.to_thread(_retrieve_across_departments, departments, query_text, query_embedding, 4)
    else:
        collection_name = current_user.department.collection_name if current_user.department else "general"
        _cn, _qt, _qe = collection_name, query_text, query_embedding
        chunks = await asyncio.to_thread(
            lambda: hybrid_search_with_metadata(
                collection_name=_cn,
                query_text=_qt,
                top_k=4,
                query_embedding=_qe,
            )
        )
        return _deduplicate_chunks(chunks, max_k=4)


def _enrich_chunks(chunks: list[dict], db: Session) -> list[dict]:
    """Enrich chunk dicts with document filename and department name."""
    enriched = []
    doc_cache = {}
    dept_cache = {}
    for c in chunks:
        doc_id = c.get("doc_id")
        filename = "Document"
        dept_name = "Knowledge Vault"
        if doc_id:
            if doc_id not in doc_cache:
                doc = db.query(Document).filter(Document.doc_id == doc_id).first()
                doc_cache[doc_id] = doc
            else:
                doc = doc_cache[doc_id]

            if doc:
                filename = doc.filename
                if doc.dept_id not in dept_cache:
                    dept = db.query(Department).filter(Department.dept_id == doc.dept_id).first()
                    dept_cache[doc.dept_id] = dept
                else:
                    dept = dept_cache[doc.dept_id]
                if dept:
                    dept_name = dept.dept_name

        enriched.append({
            "text": c["text"],
            "doc_id": doc_id,
            "chunk_index": c.get("chunk_index", 0),
            "filename": filename,
            "department_name": dept_name,
        })
    return enriched


class SessionCreate(BaseModel):
    title: str = "New Conversation"


class SessionUpdate(BaseModel):
    title: str


class QueryRequest(BaseModel):
    query_text: str
    session_id: int | None = None
    doc_id: int | None = None


class QueryResponse(BaseModel):
    answer: str
    risk_score: int
    faithfulness_score: float
    source_chunks: list
    was_blocked: bool
    session_id: int | None = None


@router.post("/query", response_model=QueryResponse)
@router.post("/query/", response_model=QueryResponse)
async def ask_question(
    request: QueryRequest,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db)
):
    query_text = request.query_text.strip()
    if not query_text:
        raise HTTPException(status_code=400, detail="Query text cannot be empty")

    # Resolve or create conversation session
    session = None
    if request.session_id:
        session = db.query(ChatSession).filter(
            ChatSession.session_id == request.session_id,
            ChatSession.user_id == current_user.user_id
        ).first()
    if not session:
        session = ChatSession(user_id=current_user.user_id, title="New Conversation")
        db.add(session)
        db.commit()
        db.refresh(session)

    # Fetch last 4 messages (2 turns) from this session to keep context compact on CPU
    history_msgs = db.query(ChatMessage).filter(
        ChatMessage.session_id == session.session_id
    ).order_by(ChatMessage.created_at.asc()).all()
    conv_history = [
        {
            "role": m.role,
            "content": m.content[:300] if m.role == "assistant" else m.content,
        }
        for m in history_msgs[-2:]
    ]

    # Save user message to chat session
    user_msg = ChatMessage(session_id=session.session_id, role="user", content=query_text)
    db.add(user_msg)
    db.commit()

    # ── Conversational Greetings Shortcut ──
    GREETINGS = {
        "hi", "hello", "hey", "greetings", "good morning", "good afternoon",
        "good evening", "salam", "assalam o alaikum", "who are you",
        "what are you", "what can you do"
    }
    clean_q = "".join(c for c in query_text.lower() if c.isalnum() or c.isspace()).strip()
    words = clean_q.split()
    if clean_q in GREETINGS or (len(words) <= 5 and any(clean_q == g for g in GREETINGS)):
        greeting_msg = (
            "Hello! I am DocScope AI, your enterprise document intelligence assistant. "
            "I can answer questions across your organization's departmental vaults (HR, Finance, IT, Legal). "
            "Ask me anything about company policies, leave, compensation, or internal documents!"
        )
        asst_msg = ChatMessage(
            session_id=session.session_id,
            role="assistant",
            content=greeting_msg,
            risk_score=0,
            faithfulness_score=1.0,
            source_chunks="[]"
        )
        db.add(asst_msg)
        query_log = Query(
            user_id=current_user.user_id,
            query_text=query_text,
            risk_score=0,
            was_blocked=False
        )
        db.add(query_log)
        db.commit()

        return QueryResponse(
            answer=greeting_msg,
            risk_score=0,
            faithfulness_score=1.0,
            source_chunks=[],
            was_blocked=False,
            session_id=session.session_id
        )

    # ── Module 3: Prompt injection detection ──
    risk_score = calculate_risk_score(query_text)

    if is_blocked(risk_score):
        log_blocked_attempt(db, current_user.user_id, query_text, risk_score)

        query_log = Query(
            user_id=current_user.user_id,
            query_text=query_text,
            risk_score=risk_score,
            was_blocked=True
        )
        db.add(query_log)

        blocked_msg = f"Query blocked — prompt injection risk detected (score: {risk_score}/100)."
        asst_msg = ChatMessage(
            session_id=session.session_id,
            role="assistant",
            content=blocked_msg,
            risk_score=risk_score,
            faithfulness_score=0.0
        )
        db.add(asst_msg)
        db.commit()

        return QueryResponse(
            answer=blocked_msg,
            risk_score=risk_score,
            faithfulness_score=0.0,
            source_chunks=[],
            was_blocked=True,
            session_id=session.session_id
        )

    # ── Module 2: Hybrid retrieval (RBAC-scoped & optional doc-targeted) ──
    # Embed question once — wrap sync HTTP in thread to avoid blocking event loop
    query_embedding = await asyncio.to_thread(generate_single_embedding, query_text)

    chunks = await _retrieve_scoped_chunks(request.doc_id, current_user, query_text, query_embedding, db)

    # ── Cross-encoder reranker ──
    if chunks:
        chunks = await asyncio.to_thread(rerank, query_text, chunks, 2)

    source_texts = [c["text"] for c in chunks] if chunks else []

    if not source_texts:
        query_log = Query(
            user_id=current_user.user_id,
            query_text=query_text,
            risk_score=risk_score,
            was_blocked=False
        )
        db.add(query_log)
        not_found_msg = "No relevant documents found in your department's knowledge base."
        asst_msg = ChatMessage(
            session_id=session.session_id,
            role="assistant",
            content=not_found_msg,
            risk_score=risk_score,
            faithfulness_score=0.0
        )
        db.add(asst_msg)
        db.commit()

        return QueryResponse(
            answer=not_found_msg,
            risk_score=risk_score,
            faithfulness_score=0.0,
            source_chunks=[],
            was_blocked=False,
            session_id=session.session_id
        )

    enriched_chunks = _enrich_chunks(chunks, db)

    # ── Redis query cache — check before calling Ollama ──
    cached = get_cached(query_text, current_user.company_id, dept_id=current_user.dept_id)
    if cached:
        # Rebuild response from cache (log query but skip LLM + faithfulness)
        query_log = Query(
            user_id=current_user.user_id,
            query_text=query_text,
            risk_score=risk_score,
            was_blocked=False
        )
        db.add(query_log)
        asst_msg = ChatMessage(
            session_id=session.session_id,
            role="assistant",
            content=cached["answer"],
            risk_score=risk_score,
            faithfulness_score=cached.get("faithfulness_score", 0.0),
            source_chunks=json.dumps(enriched_chunks)
        )
        db.add(asst_msg)
        db.commit()
        return QueryResponse(
            answer=cached["answer"] + " *(cached)*",
            risk_score=risk_score,
            faithfulness_score=cached.get("faithfulness_score", 0.0),
            source_chunks=enriched_chunks,
            was_blocked=False,
            session_id=session.session_id,
        )

    # ── Module 2: LLM answer generation with conversational memory ──
    answer = await asyncio.to_thread(generate_answer, query_text, source_texts, conv_history)

    if not answer or not answer.strip():
        answer = "The system generated an empty response. Please try a shorter question."

    # ── Module 4: Faithfulness scoring ──
    faithfulness_result = await score_faithfulness(answer, source_texts)
    faithfulness_score = faithfulness_result["score"]

    # Store in Redis cache for identical future queries (1h TTL)
    set_cached(
        query_text,
        current_user.company_id,
        {
            "answer": answer,
            "faithfulness_score": faithfulness_score,
        },
        dept_id=current_user.dept_id,
    )

    # Log query
    query_log = Query(
        user_id=current_user.user_id,
        query_text=query_text,
        risk_score=risk_score,
        was_blocked=False
    )
    db.add(query_log)
    db.commit()

    # Log response with faithfulness
    response_log = Response(
        query_id=query_log.query_id,
        response_text=answer,
        faithfulness_score=faithfulness_score,
        is_flagged=faithfulness_result.get("is_flagged", False)
    )
    db.add(response_log)

    # Record assistant message
    asst_msg = ChatMessage(
        session_id=session.session_id,
        role="assistant",
        content=answer,
        risk_score=risk_score,
        faithfulness_score=faithfulness_score,
        source_chunks=json.dumps(enriched_chunks)
    )
    db.add(asst_msg)

    # Auto-title session if default
    if session.title in ("New Conversation", "Untitled Chat", ""):
        clean_words = query_text.replace("?", "").replace("!", "").split()[:5]
        session.title = " ".join(clean_words).capitalize() if clean_words else "Conversation"
    session.updated_at = datetime.utcnow()
    db.commit()

    return QueryResponse(
        answer=answer,
        risk_score=risk_score,
        faithfulness_score=round(faithfulness_score, 4),
        source_chunks=enriched_chunks,
        was_blocked=False,
        session_id=session.session_id
    )


@router.post("/query/stream")
@router.post("/query/stream/")
async def ask_question_stream(
    request: QueryRequest,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db)
):
    """
    Streaming query endpoint with Server-Sent Events (SSE) and Conversational Memory.
    Streams LLM tokens in real time while enforcing prompt injection checks,
    RBAC retrieval, multi-turn context, and post-generation faithfulness evaluation.
    """
    query_text = request.query_text.strip()
    if not query_text:
        raise HTTPException(status_code=400, detail="Query text cannot be empty")

    session = None
    if request.session_id:
        session = db.query(ChatSession).filter(
            ChatSession.session_id == request.session_id,
            ChatSession.user_id == current_user.user_id
        ).first()
    if not session:
        session = ChatSession(user_id=current_user.user_id, title="New Conversation")
        db.add(session)
        db.commit()
        db.refresh(session)

    # Fetch last 4 messages (2 turns) from this session to keep context compact on CPU
    history_msgs = db.query(ChatMessage).filter(
        ChatMessage.session_id == session.session_id
    ).order_by(ChatMessage.created_at.asc()).all()
    conv_history = [
        {
            "role": m.role,
            "content": m.content[:300] if m.role == "assistant" else m.content,
        }
        for m in history_msgs[-2:]
    ]

    # Save user message
    user_msg = ChatMessage(session_id=session.session_id, role="user", content=query_text)
    db.add(user_msg)
    db.commit()

    session_id = session.session_id
    user_id = current_user.user_id

    # ── Conversational Greetings Shortcut ──
    GREETINGS = {
        "hi", "hello", "hey", "greetings", "good morning", "good afternoon",
        "good evening", "salam", "assalam o alaikum", "who are you",
        "what are you", "what can you do"
    }
    clean_q = "".join(c for c in query_text.lower() if c.isalnum() or c.isspace()).strip()
    words = clean_q.split()
    if clean_q in GREETINGS or (len(words) <= 5 and any(clean_q == g for g in GREETINGS)):
        greeting_msg = (
            "Hello! I am DocScope AI, your enterprise document intelligence assistant. "
            "I can answer questions across your organization's departmental vaults (HR, Finance, IT, Legal). "
            "Ask me anything about company policies, leave, compensation, or internal documents!"
        )
        asst_msg = ChatMessage(
            session_id=session_id,
            role="assistant",
            content=greeting_msg,
            risk_score=0,
            faithfulness_score=1.0,
            source_chunks="[]"
        )
        db.add(asst_msg)
        query_log = Query(
            user_id=user_id,
            query_text=query_text,
            risk_score=0,
            was_blocked=False
        )
        db.add(query_log)
        db.commit()

        async def greeting_generator():
            yield f"data: {json.dumps({'type': 'sources', 'risk_score': 0, 'source_chunks': [], 'session_id': session_id})}\n\n"
            for word in greeting_msg.split(" "):
                yield f"data: {json.dumps({'type': 'token', 'token': word + ' '})}\n\n"
                await asyncio.sleep(0.015)
            yield f"data: {json.dumps({'type': 'done', 'session_id': session_id, 'session_title': 'Greeting', 'answer': greeting_msg, 'risk_score': 0, 'faithfulness_score': 1.0, 'is_flagged': False, 'source_chunks': [], 'was_blocked': False})}\n\n"

        return StreamingResponse(
            greeting_generator(),
            media_type="text/event-stream",
            headers={
                "Cache-Control": "no-cache",
                "Connection": "keep-alive",
                "X-Accel-Buffering": "no",
            }
        )

    # ── Module 3: Prompt injection detection ──
    risk_score = calculate_risk_score(query_text)

    if is_blocked(risk_score):
        log_blocked_attempt(db, user_id, query_text, risk_score)

        query_log = Query(
            user_id=user_id,
            query_text=query_text,
            risk_score=risk_score,
            was_blocked=True
        )
        db.add(query_log)

        blocked_msg = f"Query blocked — prompt injection risk detected (score: {risk_score}/100)."
        asst_msg = ChatMessage(
            session_id=session_id,
            role="assistant",
            content=blocked_msg,
            risk_score=risk_score,
            faithfulness_score=0.0
        )
        db.add(asst_msg)
        db.commit()

        async def blocked_generator():
            yield f"data: {json.dumps({'type': 'blocked', 'answer': blocked_msg, 'risk_score': risk_score, 'faithfulness_score': 0.0, 'source_chunks': [], 'was_blocked': True, 'session_id': session_id})}\n\n"

        return StreamingResponse(
            blocked_generator(),
            media_type="text/event-stream",
            headers={
                "Cache-Control": "no-cache",
                "Connection": "keep-alive",
                "X-Accel-Buffering": "no",
            }
        )

    # ── Module 2: Hybrid retrieval (RBAC-scoped & optional doc-targeted) ──
    # Embed question once — wrap sync HTTP in thread to avoid blocking event loop
    query_embedding = await asyncio.to_thread(generate_single_embedding, query_text)

    # Perform scoped retrieval and metadata enrichment while DB session is open
    chunks = await _retrieve_scoped_chunks(request.doc_id, current_user, query_text, query_embedding, db)

    # ── Cross-encoder reranker ──
    if chunks:
        chunks = await asyncio.to_thread(rerank, query_text, chunks, 2)

    source_texts = [c["text"] for c in chunks] if chunks else []

    if not source_texts:
        query_log = Query(
            user_id=user_id,
            query_text=query_text,
            risk_score=risk_score,
            was_blocked=False
        )
        db.add(query_log)
        not_found_msg = "No relevant documents found in your department's knowledge base."
        asst_msg = ChatMessage(
            session_id=session_id,
            role="assistant",
            content=not_found_msg,
            risk_score=risk_score,
            faithfulness_score=0.0
        )
        db.add(asst_msg)
        db.commit()

        async def not_found_generator():
            yield f"data: {json.dumps({'type': 'not_found', 'answer': not_found_msg, 'risk_score': risk_score, 'faithfulness_score': 0.0, 'source_chunks': [], 'was_blocked': False, 'session_id': session_id})}\n\n"

        return StreamingResponse(
            not_found_generator(),
            media_type="text/event-stream",
            headers={
                "Cache-Control": "no-cache",
                "Connection": "keep-alive",
                "X-Accel-Buffering": "no",
            }
        )

    enriched_chunks = _enrich_chunks(chunks, db)

    async def event_generator():
        # Send retrieved source chunks with metadata first
        yield f"data: {json.dumps({'type': 'sources', 'risk_score': risk_score, 'source_chunks': enriched_chunks, 'session_id': session_id})}\n\n"

        # ── Module 2: Stream LLM answer generation with conversational memory ──
        full_answer = ""
        async for token in generate_answer_stream(query_text, source_texts, conv_history):
            full_answer += token
            yield f"data: {json.dumps({'type': 'token', 'token': token})}\n\n"

        if not full_answer.strip():
            full_answer = "The system generated an empty response. Please try a shorter question."

        # ── Module 4: Faithfulness scoring ──
        faithfulness_result = await score_faithfulness(full_answer, source_texts)
        faithfulness_score = faithfulness_result["score"]

        # Log query and response in PostgreSQL with a dedicated session
        with SessionLocal() as stream_db:
            query_log = Query(
                user_id=user_id,
                query_text=query_text,
                risk_score=risk_score,
                was_blocked=False
            )
            stream_db.add(query_log)
            stream_db.commit()

            response_log = Response(
                query_id=query_log.query_id,
                response_text=full_answer,
                faithfulness_score=faithfulness_score,
                is_flagged=faithfulness_result.get("is_flagged", False)
            )
            stream_db.add(response_log)

            # Record assistant message in chat session
            asst_msg = ChatMessage(
                session_id=session_id,
                role="assistant",
                content=full_answer,
                risk_score=risk_score,
                faithfulness_score=faithfulness_score,
                source_chunks=json.dumps(enriched_chunks)
            )
            stream_db.add(asst_msg)

            # Update session title if default
            sess = stream_db.query(ChatSession).filter(ChatSession.session_id == session_id).first()
            if sess:
                if sess.title in ("New Conversation", "Untitled Chat", ""):
                    clean_words = query_text.replace("?", "").replace("!", "").split()[:5]
                    sess.title = " ".join(clean_words).capitalize() if clean_words else "Conversation"
                sess.updated_at = datetime.utcnow()
                stream_db.commit()
                title = sess.title
            else:
                title = "Conversation"

        # Send final completion event with all scores, enriched sources, and session details
        yield f"data: {json.dumps({'type': 'done', 'session_id': session_id, 'session_title': title, 'answer': full_answer, 'risk_score': risk_score, 'faithfulness_score': round(faithfulness_score, 4), 'is_flagged': faithfulness_result.get('is_flagged', False), 'source_chunks': enriched_chunks, 'was_blocked': False})}\n\n"

    return StreamingResponse(
        event_generator(),
        media_type="text/event-stream",
        headers={
            "Cache-Control": "no-cache",
            "Connection": "keep-alive",
            "X-Accel-Buffering": "no",
        }
    )


# ─── Multi-Turn Chat Sessions Endpoints ───

@router.get("/chat/sessions")
def list_chat_sessions(
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db)
):
    """List all chat sessions for the current user."""
    sessions = db.query(ChatSession).filter(
        ChatSession.user_id == current_user.user_id
    ).order_by(ChatSession.updated_at.desc()).all()

    return [
        {
            "session_id": s.session_id,
            "title": s.title,
            "created_at": s.created_at.isoformat() if s.created_at else None,
            "updated_at": s.updated_at.isoformat() if s.updated_at else None,
            "message_count": len(s.messages) if s.messages else 0,
        }
        for s in sessions
    ]


@router.post("/chat/sessions")
def create_chat_session(
    payload: SessionCreate,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db)
):
    """Create a new chat conversation session."""
    session = ChatSession(
        user_id=current_user.user_id,
        title=payload.title.strip() or "New Conversation"
    )
    db.add(session)
    db.commit()
    db.refresh(session)
    return {
        "session_id": session.session_id,
        "title": session.title,
        "created_at": session.created_at.isoformat() if session.created_at else None,
        "updated_at": session.updated_at.isoformat() if session.updated_at else None,
        "message_count": 0,
    }


@router.get("/chat/sessions/{session_id}")
def get_chat_session(
    session_id: int,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db)
):
    """Get full message history for a specific chat session."""
    session = db.query(ChatSession).filter(
        ChatSession.session_id == session_id,
        ChatSession.user_id == current_user.user_id
    ).first()
    if not session:
        raise HTTPException(status_code=404, detail="Conversation session not found")

    messages_data = []
    for m in session.messages:
        parsed_chunks = []
        if m.source_chunks:
            try:
                parsed_chunks = json.loads(m.source_chunks)
            except Exception:
                parsed_chunks = []
        messages_data.append({
            "message_id": m.message_id,
            "role": m.role,
            "content": m.content,
            "risk_score": m.risk_score,
            "faithfulness_score": m.faithfulness_score,
            "source_chunks": parsed_chunks,
            "created_at": m.created_at.isoformat() if m.created_at else None,
        })

    return {
        "session_id": session.session_id,
        "title": session.title,
        "created_at": session.created_at.isoformat() if session.created_at else None,
        "updated_at": session.updated_at.isoformat() if session.updated_at else None,
        "messages": messages_data,
    }


@router.patch("/chat/sessions/{session_id}")
def rename_chat_session(
    session_id: int,
    payload: SessionUpdate,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db)
):
    """Rename a conversation session title."""
    session = db.query(ChatSession).filter(
        ChatSession.session_id == session_id,
        ChatSession.user_id == current_user.user_id
    ).first()
    if not session:
        raise HTTPException(status_code=404, detail="Conversation session not found")

    session.title = payload.title.strip() or "Untitled Chat"
    session.updated_at = datetime.utcnow()
    db.commit()
    return {"status": "success", "session_id": session.session_id, "title": session.title}


@router.delete("/chat/sessions/{session_id}")
def delete_chat_session(
    session_id: int,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db)
):
    """Delete a conversation session and all its messages."""
    session = db.query(ChatSession).filter(
        ChatSession.session_id == session_id,
        ChatSession.user_id == current_user.user_id
    ).first()
    if not session:
        raise HTTPException(status_code=404, detail="Conversation session not found")

    db.delete(session)
    db.commit()
    return {"status": "deleted", "session_id": session_id}


@router.get("/query/history")
def get_my_query_history(
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db)
):
    """Get current user's query history."""
    queries = db.query(Query).filter(
        Query.user_id == current_user.user_id
    ).order_by(Query.timestamp.desc()).limit(50).all()

    results = []
    for q in queries:
        resp = db.query(Response).filter(Response.query_id == q.query_id).first()
        results.append({
            "id": q.query_id,
            "query_text": q.query_text,
            "risk_score": q.risk_score,
            "was_blocked": q.was_blocked,
            "faithfulness_score": resp.faithfulness_score if resp else None,
            "is_flagged": resp.is_flagged if resp else None,
            "answer": resp.response_text if resp else None,
            "created_at": q.timestamp.isoformat() if q.timestamp else None
        })

    return results


@router.get("/query/documents/{doc_id}/view")
def view_document_with_chunks(
    doc_id: int,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db)
):
    """
    Retrieve full document metadata and all reconstructed chunks in order.
    Enforces strict RBAC:
    - Platform owner: can view any document across any company.
    - Company admin: can view any document belonging to their company.
    - Employee: can view documents belonging to their own department.
    """
    doc = db.query(Document).filter(Document.doc_id == doc_id).first()
    if not doc:
        raise HTTPException(status_code=404, detail="Document not found")

    dept = db.query(Department).filter(Department.dept_id == doc.dept_id).first()
    if not dept:
        raise HTTPException(status_code=404, detail="Department not found")

    role_str = getattr(current_user.role, "value", str(current_user.role))
    if role_str == "owner":
        pass
    elif role_str == "admin":
        if current_user.dept_id is not None:
            if doc.dept_id != current_user.dept_id:
                raise HTTPException(status_code=403, detail="Forbidden: Document is outside your department.")
        elif current_user.company_id is not None and dept.company_id != current_user.company_id:
            raise HTTPException(status_code=403, detail="Forbidden: You cannot access documents of another company.")
    else:
        if current_user.dept_id != doc.dept_id:
            raise HTTPException(status_code=403, detail="Forbidden: You can only view documents in your department.")

    chunks = get_document_chunks(dept.collection_name, doc_id)

    return {
        "doc_id": doc.doc_id,
        "filename": doc.filename,
        "dept_id": doc.dept_id,
        "department_name": dept.dept_name,
        "chunk_count": doc.chunk_count,
        "uploaded_at": doc.uploaded_at.isoformat() if doc.uploaded_at else None,
        "chunks": chunks,
        "full_text": "\n\n".join([c["text"] for c in chunks]),
    }


@router.post("/query/documents/{doc_id}/summarize")
async def summarize_document(
    doc_id: int,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """
    Generate an AI Executive Summary for a document.
    Reconstructs the document text, extracts the top key sections,
    and prompts the local LLM to produce structured executive takeaways.
    """
    doc = db.query(Document).filter(Document.doc_id == doc_id).first()
    if not doc:
        raise HTTPException(status_code=404, detail="Document not found")

    dept = db.query(Department).filter(Department.dept_id == doc.dept_id).first()
    if not dept:
        raise HTTPException(status_code=404, detail="Department not found")

    role_str = getattr(current_user.role, "value", str(current_user.role))
    if role_str == "owner":
        pass
    elif role_str == "admin":
        if current_user.dept_id is not None:
            if doc.dept_id != current_user.dept_id:
                raise HTTPException(status_code=403, detail="Forbidden: Document is outside your department.")
        elif current_user.company_id is not None and dept.company_id != current_user.company_id:
            raise HTTPException(status_code=403, detail="Forbidden: You cannot access documents of another company.")
    else:
        if current_user.dept_id != doc.dept_id:
            raise HTTPException(status_code=403, detail="Forbidden: You can only view documents in your department.")

    chunks = get_document_chunks(dept.collection_name, doc_id)
    if not chunks:
        return {
            "doc_id": doc_id,
            "filename": doc.filename,
            "summary": "This document has no indexed text chunks.",
            "department": dept.dept_name,
            "total_chunks_analyzed": 0,
        }

    # Aggregate text up to 2500 characters to keep CPU generation fast (~5-10s)
    sample_text = "\n\n".join([c["text"] for c in chunks[:5]])[:2500]

    summary_prompt = (
        f"You are DocScope AI. Provide a concise, structured Executive Summary of the following document:\n\n"
        f"--- DOCUMENT START ---\n{sample_text}\n--- DOCUMENT END ---\n\n"
        f"Format your response as:\n"
        f"### Executive Overview\n(2 concise sentences)\n\n"
        f"### Key Takeaways\n- Point 1\n- Point 2\n- Point 3\n\n"
        f"### Department & Classification\nDepartment: {dept.dept_name} • Vault Clearance: Confidential"
    )

    from services.llm_service import generate_answer
    summary = await asyncio.to_thread(generate_answer, summary_prompt, [sample_text], [])

    # Calculate Risk Radar based on document text patterns
    lower_text = sample_text.lower()
    risk_score = 20
    detected_entities = []

    if any(k in lower_text for k in ["salary", "payroll", "budget", "cost", "price", "usd", "rs", "payment", "revenue", "financial", "invoice"]):
        detected_entities.append("Financial & Accounts")
        risk_score += 25
    if any(k in lower_text for k in ["email", "phone", "ssn", "cnic", "passport", "dob", "address", "employee id", "patient", "medical"]):
        detected_entities.append("PII & Identifiable Data")
        risk_score += 25
    if any(k in lower_text for k in ["confidential", "restricted", "proprietary", "trade secret", "internal use only", "classified"]):
        detected_entities.append("Confidentiality Notice")
        risk_score += 25
    if any(k in lower_text for k in ["compliance", "audit", "policy", "penalty", "termination", "legal", "liability", "regulation"]):
        detected_entities.append("Regulatory / Compliance Mandate")
        risk_score += 15

    risk_score = min(risk_score, 95)
    conf_level = "RESTRICTED" if risk_score >= 70 else "CONFIDENTIAL" if risk_score >= 45 else "INTERNAL"

    return {
        "doc_id": doc_id,
        "filename": doc.filename,
        "department": dept.dept_name,
        "summary": summary.strip() if summary else "No summary could be generated.",
        "total_chunks_analyzed": min(len(chunks), 5),
        "risk_radar": {
            "confidentiality_level": conf_level,
            "risk_score": risk_score,
            "detected_entities": detected_entities if detected_entities else ["General Operational Records"],
            "has_pii": "PII & Identifiable Data" in detected_entities,
        },
    }


@router.get("/query/documents")
def list_accessible_documents(
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """
    List all documents accessible to the current user for query targeting.
    - Owner: all documents across all companies
    - Admin: all documents in their company
    - Employee: all documents in their department
    """
    role_str = getattr(current_user.role, "value", str(current_user.role))
    query = db.query(Document)

    if role_str == "owner":
        pass
    elif role_str == "admin":
        if current_user.dept_id is not None:
            query = query.filter(Document.dept_id == current_user.dept_id)
        elif current_user.company_id is not None:
            company_dept_ids = [
                d.dept_id for d in db.query(Department).filter(Department.company_id == current_user.company_id).all()
            ]
            query = query.filter(Document.dept_id.in_(company_dept_ids))
    else:
        query = query.filter(Document.dept_id == current_user.dept_id)

    docs = query.order_by(Document.uploaded_at.desc()).all()
    return [
        {
            "doc_id": d.doc_id,
            "filename": d.filename,
            "dept_id": d.dept_id,
            "department_name": d.department.dept_name if d.department else "General",
            "chunk_count": d.chunk_count,
            "uploaded_at": d.uploaded_at.isoformat() if d.uploaded_at else None,
            "status": getattr(d, "status", "ready"),
        }
        for d in docs
    ]