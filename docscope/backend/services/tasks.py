"""
Celery tasks for async document processing.

Task lifecycle:
  1. upload_document() saves file (MinIO or local) → creates Document(status=processing) → enqueues process_document_task
  2. process_document_task() runs in Celery worker:
       extract text → chunk → embed → store in ChromaDB → mark Document(status=ready)
  3. Flutter polls GET /admin/upload/status/{doc_id} until status != processing
"""
import logging
import os
import tempfile
from services.celery_app import celery_app

logger = logging.getLogger(__name__)


@celery_app.task(
    bind=True,
    name="services.tasks.process_document_task",
    max_retries=3,
    default_retry_delay=10,
    autoretry_for=(Exception,),
    retry_backoff=True,
)
def process_document_task(self, doc_id: int, file_path: str, collection_name: str):
    """
    Process a document asynchronously:
      1. Download bytes from MinIO / read local file
      2. Extract text (OCR if image/scanned PDF)
      3. Chunk text
      4. Generate embeddings via Ollama nomic-embed-text
      5. Store in ChromaDB
      6. Update Document.status = 'ready', chunk_count = N
      7. On failure → Document.status = 'failed', error_message stored
    """
    # Import here (inside worker process) to avoid heavy imports on API startup
    from database import SessionLocal
    from models import Document
    from utils.ocr import extract_text
    from services.document_processor import process_document as chunk_text
    from services.embedding_service import generate_embeddings
    from services.chromadb_service import add_chunks_to_collection
    from services.minio_service import download_file_bytes
    import tempfile

    db = SessionLocal()
    tmp_path = None

    try:
        logger.info(f"[Task] Processing doc_id={doc_id}, file_path={file_path}")

        doc = db.query(Document).filter(Document.doc_id == doc_id).first()
        if not doc:
            logger.error(f"[Task] Document {doc_id} not found in DB")
            return {"status": "failed", "error": "Document not found"}

        # ── Step 1: Get file bytes ──────────────────────────────────────────
        file_bytes = download_file_bytes(file_path)

        # Write to a temp file so extract_text() can open it normally
        suffix = os.path.splitext(file_path)[-1] or ".bin"
        with tempfile.NamedTemporaryFile(suffix=suffix, delete=False) as tmp:
            tmp.write(file_bytes)
            tmp_path = tmp.name

        # ── Step 2: Extract text ───────────────────────────────────────────
        raw_text = extract_text(tmp_path)
        if not raw_text or not raw_text.strip():
            raise ValueError("Could not extract any text from the document")

        # ── Step 3: Chunk ──────────────────────────────────────────────────
        chunks = chunk_text(raw_text)
        if not chunks:
            raise ValueError("Document produced no usable text chunks after processing")

        # ── Step 4: Embed ──────────────────────────────────────────────────
        embeddings = generate_embeddings(chunks)

        # ── Step 5: Store in ChromaDB ──────────────────────────────────────
        add_chunks_to_collection(
            collection_name=collection_name,
            doc_id=doc_id,
            chunks=chunks,
            embeddings=embeddings,
        )

        # ── Step 6: Mark ready ─────────────────────────────────────────────
        doc.status = "ready"
        doc.chunk_count = len(chunks)
        doc.error_message = None
        db.commit()
        logger.info(f"[Task] doc_id={doc_id} → ready ({len(chunks)} chunks)")
        return {"status": "ready", "doc_id": doc_id, "chunk_count": len(chunks)}

    except Exception as exc:
        logger.error(f"[Task] doc_id={doc_id} failed: {exc}")
        try:
            doc = db.query(Document).filter(Document.doc_id == doc_id).first()
            if doc:
                doc.status = "failed"
                doc.error_message = str(exc)[:500]
                db.commit()
        except Exception as db_err:
            logger.error(f"[Task] Could not update doc status to failed: {db_err}")
        raise self.retry(exc=exc)

    finally:
        db.close()
        if tmp_path and os.path.exists(tmp_path):
            try:
                os.remove(tmp_path)
            except OSError:
                pass
