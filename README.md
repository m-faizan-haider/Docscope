# DocScope — Enterprise Sovereign Document Intelligence

DocScope is an on-premise, role-based Retrieval-Augmented Generation (RAG) and AI security platform. Organizations can index internal documents per department, query them with grounded citations and faithfulness scoring, and monitor prompt-injection attempts locally without sending data to external APIs.

---

## Architecture & Stack

- **Backend API:** FastAPI (`docscope/backend`) with JWT authentication, RBAC, prompt-injection defense (pattern + TF-IDF LogisticRegression classifier), hybrid retrieval (ChromaDB + BM25 + RRF + CrossEncoder reranking), and sentence-level faithfulness scoring.
- **Async Indexing:** Celery + Redis for background document parsing, OCR (`tesseract`), chunking, and embedding.
- **Databases & Storage:** PostgreSQL 16 (relational metadata, users, audit logs, alerts) and ChromaDB 0.5.0 (per-department vector collections).
- **Local AI Runtime:** Ollama (`qwen2.5:3b` for chat/answering, `nomic-embed-text` for embeddings and faithfulness verification).
- **Frontend:** Flutter (`docscope_flutter/docscope_flutter`) targeting Web (`docscope/frontend`, served via `serve.py`) and Android.

---

## Running with Docker Compose

1. **Prerequisites:** Docker Desktop, Python 3.10+ (for the web portal proxy `serve.py`), and at least 16 GB RAM recommended.
2. **Create your `.env` file from `.env.example`:**
   ```bash
   cp docscope/.env.example docscope/.env
   ```
   Open `docscope/.env` and replace every `change-me` placeholder (`POSTGRES_PASSWORD`, `DATABASE_URL`, `JWT_SECRET_KEY`, `DOCSCOPE_LICENSE_SECRET`, and optional SMTP/MinIO credentials) with strong random secrets. **Never commit `.env` to version control.**
3. **Start the backend stack:**
   ```bash
   cd docscope
   docker compose up -d
   ```
4. **Pull the local Ollama models (first run):**
   ```bash
   docker compose exec ollama ollama pull qwen2.5:3b
   docker compose exec ollama ollama pull nomic-embed-text
   ```
5. **Start the Web Portal:**
   ```bash
   cd docscope/frontend
   python serve.py
   ```
   Open `http://localhost:3000` (API Swagger docs at `http://localhost:8080/docs`).

Alternatively, on Windows you can run `DocScope-Start.bat` and `DocScope-Stop.bat`.
