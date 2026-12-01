from fastapi import FastAPI, Request
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse
from contextlib import asynccontextmanager
from passlib.context import CryptContext
from sqlalchemy import text
import os
import time
import collections

from database import engine, Base, SessionLocal
from models import User, Department
from routes import auth, admin, query, owner
from config import get_settings

settings = get_settings()
pwd_context = CryptContext(schemes=["bcrypt"], deprecated="auto")

# ─── Simple in-memory rate limiter (20 query requests / minute per IP) ───
# Tracks timestamps of recent /query requests per IP address.
# No external dependency — works out of the box.
_rate_limit_store: dict = collections.defaultdict(list)
_RATE_LIMIT_MAX = 20       # max requests
_RATE_LIMIT_WINDOW = 60    # seconds


def seed_default_data():
    """Create default departments, admin user, and platform owner faizan on startup."""
    db = SessionLocal()
    try:
        # Check/create default departments
        if not db.query(Department).first():
            departments = [
                Department(dept_name="HR", collection_name="hr_docs"),
                Department(dept_name="Finance", collection_name="finance_docs"),
                Department(dept_name="IT", collection_name="it_docs"),
                Department(dept_name="Legal", collection_name="legal_docs"),
            ]
            db.add_all(departments)
            db.commit()
            print("--- Seeded default departments: HR, Finance, IT, Legal ---")

        it_dept = db.query(Department).filter(Department.dept_name == "IT").first()
        dept_id = it_dept.dept_id if it_dept else 1

        # Ensure default admin exists and is active (only seeded when SEED_ADMIN_PASSWORD is set)
        admin_user = db.query(User).filter(User.username == "admin").first()
        seed_admin_pw = os.getenv("SEED_ADMIN_PASSWORD", "")
        if not admin_user and seed_admin_pw:
            admin_user = User(
                username="admin",
                password_hash=pwd_context.hash(seed_admin_pw),
                dept_id=dept_id,
                role="admin",
                is_active=True,
            )
            db.add(admin_user)
            db.commit()
            print("--- Seeded default admin account ---")
        elif admin_user and not admin_user.is_active:
            admin_user.is_active = True
            db.commit()

        # Ensure platform owner faizan exists and is active with role 'owner'
        owner_user = db.query(User).filter(User.username == "faizan").first()
        seed_owner_pw = os.getenv("SEED_OWNER_PASSWORD", "")
        if not owner_user and seed_owner_pw:
            owner_user = User(
                username="faizan",
                password_hash=pwd_context.hash(seed_owner_pw),
                dept_id=dept_id,
                role="owner",
                is_active=True,
            )
            db.add(owner_user)
            db.commit()
            print("--- Seeded platform owner account ---")
        elif owner_user:
            changed = False
            if not owner_user.is_active:
                owner_user.is_active = True
                changed = True
            if owner_user.role != "owner":
                owner_user.role = "owner"
                changed = True
            if changed:
                db.commit()

    finally:
        db.close()


async def _warmup_ollama():
    """Pre-warm Ollama LLM and embedding models in background so the first user doesn't wait."""
    try:
        import httpx
        from services.llm_service import OLLAMA_CHAT_URL, LLM_MODEL
        from services.hallucination_detector import EMBED_MODEL
        from services.reranker import rerank
        await asyncio.to_thread(rerank, "warmup", [{"text": "warmup"}], 1)
        async with httpx.AsyncClient(timeout=120.0) as client:
            # Warm up LLM — give it 2 minutes to load on CPU
            await client.post(
                OLLAMA_CHAT_URL,
                json={
                    "model": LLM_MODEL,
                    "messages": [{"role": "user", "content": "hi"}],
                    "stream": False,
                    "options": {"num_predict": 3},
                },
            )
            # Warm up Embeddings
            await client.post(
                f"{settings.ollama_url}/api/embed",
                json={
                    "model": EMBED_MODEL,
                    "input": ["warmup"],
                },
            )
            print("--- Ollama models pre-warmed successfully ---")
    except Exception as e:
        print(f"--- Ollama warmup notice: {e} ---")


@asynccontextmanager
async def lifespan(app: FastAPI):
    """Startup: create tables, seed data, and pre-warm models. Shutdown: cleanup."""
    # Create all tables
    Base.metadata.create_all(bind=engine)
    print("--- Database tables created ---")

    # Ensure backwards-compatible migrations on existing tables
    try:
        with engine.connect() as conn:
            conn.execute(text("ALTER TABLE documents ADD COLUMN IF NOT EXISTS file_path VARCHAR(500);"))
            conn.execute(text("ALTER TABLE departments DROP CONSTRAINT IF EXISTS departments_dept_name_key;"))
            conn.execute(text("DO $$ BEGIN IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'uq_company_dept_name') THEN ALTER TABLE departments ADD CONSTRAINT uq_company_dept_name UNIQUE (company_id, dept_name); END IF; END $$;"))
            # Phase 1 migrations — add new columns if they don't exist yet
            conn.execute(text("ALTER TABLE companies ADD COLUMN IF NOT EXISTS status VARCHAR(20) DEFAULT 'active';"))
            conn.execute(text("ALTER TABLE companies ADD COLUMN IF NOT EXISTS industry VARCHAR(100);"))
            conn.execute(text("ALTER TABLE companies ADD COLUMN IF NOT EXISTS deployment_model VARCHAR(20) DEFAULT 'self_hosted';"))
            # Phase 2 migrations — async document processing
            conn.execute(text("ALTER TABLE documents ADD COLUMN IF NOT EXISTS status VARCHAR(20) DEFAULT 'ready';"))
            conn.execute(text("ALTER TABLE documents ADD COLUMN IF NOT EXISTS error_message TEXT;"))
            # Backfill: existing docs are already processed, mark them ready
            conn.execute(text("UPDATE documents SET status='ready' WHERE status IS NULL;"))
            conn.commit()
    except Exception as e:
        print(f"--- Migration check: {e} ---")

    # Seed defaults
    seed_default_data()

    # Pre-warm models asynchronously
    import asyncio
    asyncio.create_task(_warmup_ollama())

    yield

    # Shutdown cleanup (if needed later)
    print("--- Shutting down ---")


# ─── App Setup ───

app = FastAPI(
    title="DocScope API",
    description="Secure AI Document Intelligence Platform with Role-Based Access Control",
    version="1.0.0",
    lifespan=lifespan,
)

# CORS — MUST be outermost middleware so all responses (including 429) carry CORS headers.
# allow_origin_regex matches http://localhost:<any-port> for Flutter Web dev.
app.add_middleware(
    CORSMiddleware,
    allow_origin_regex=r"https?://.*",
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
    expose_headers=["*"],
)

# ─── Rate Limiting Middleware (20 /query requests per IP per minute) ───
# Registered AFTER CORS so it runs inside CORS — 429 responses will still have CORS headers.
@app.middleware("http")
async def rate_limit_query(request: Request, call_next):
    if request.url.path.startswith("/query"):
        client_ip = request.client.host if request.client else "unknown"
        now = time.time()
        timestamps = _rate_limit_store[client_ip]
        # Keep only timestamps within the window
        _rate_limit_store[client_ip] = [t for t in timestamps if now - t < _RATE_LIMIT_WINDOW]
        if len(_rate_limit_store[client_ip]) >= _RATE_LIMIT_MAX:
            return JSONResponse(
                status_code=429,
                content={"detail": "Too many requests. Please wait a moment and try again."}
            )
        _rate_limit_store[client_ip].append(now)
    return await call_next(request)

# ─── Routes ───
app.include_router(auth.router)
app.include_router(admin.router)
app.include_router(owner.router)
app.include_router(query.router)


@app.get("/", tags=["Health"])
def health_check():
    return {
        "status": "running",
        "project": "DocScope",
        "version": "1.0.0",
        "module": "1 — Auth + Document Pipeline + Self-Registration",
    }


@app.get("/health", tags=["Health"])
def health_alias():
    return {"status": "ok"}


@app.get("/register/info", tags=["Public"])
def registration_info():
    """Public endpoint: returns registration form metadata (industries, plans, deployment options)."""
    from models.models import VALID_INDUSTRIES, PLAN_LIMITS
    return {
        "industries": VALID_INDUSTRIES,
        "deployment_models": [
            {"value": "self_hosted", "label": "Self-Hosted (runs on your server)", "recommended": True},
            {"value": "cloud",       "label": "Cloud-Hosted (we manage it for you)", "recommended": False},
        ],
        "plans": [
            {
                "tier": tier,
                "max_users":         limits["max_users"],
                "max_docs":          limits["max_docs"],
                "max_queries_month": limits["max_queries_month"],
            }
            for tier, limits in PLAN_LIMITS.items()
        ],
    }
