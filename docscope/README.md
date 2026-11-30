# DocScope — Module 1: Auth + Document Pipeline

Secure AI Document Intelligence Platform with Role-Based Access Control.

## What This Module Does

- JWT authentication with role-based access (employee / admin)
- Department management (each department gets its own ChromaDB collection)
- Document upload with automatic OCR for scanned PDFs
- Text cleaning, chunking, and embedding generation (all-MiniLM-L6-v2)
- Department-partitioned vector storage in ChromaDB
- Basic query endpoint (retrieval only — LLM answer generation comes in Module 2)
- Full audit logging in PostgreSQL
- Admin dashboard stats endpoint

## Setup

### 1. Clone and configure

```bash
cp .env.example .env
# Edit .env — change JWT_SECRET_KEY to a random string
```

### 2. Start everything with Docker

```bash
docker-compose up --build
```

This starts three services:
- **PostgreSQL** on port 5432
- **ChromaDB** on port 8000
- **FastAPI** on port 8080

On first run, the system automatically:
- Creates all database tables
- Seeds 4 departments: HR, Finance, IT, Legal
- Creates a default admin (when `SEED_ADMIN_PASSWORD` is configured in `.env`): `username=admin`, `password=<your-admin-password>`

### 3. Test it

Open http://localhost:8080/docs — this is the FastAPI auto-generated API docs (Swagger UI).

## API Endpoints

### Auth
| Method | Endpoint | Description |
|--------|----------|-------------|
| POST | `/auth/login` | Login → get JWT token |

### Admin (requires admin JWT)
| Method | Endpoint | Description |
|--------|----------|-------------|
| POST | `/admin/departments` | Create a department |
| GET | `/admin/departments` | List all departments |
| POST | `/admin/users` | Create a user |
| GET | `/admin/users` | List all users |
| PATCH | `/admin/users/{id}/deactivate` | Deactivate a user |
| POST | `/admin/upload` | Upload document to a department |
| GET | `/admin/documents` | List documents (optional dept filter) |
| GET | `/admin/dashboard` | Dashboard stats |
| GET | `/admin/audit-logs` | Recent query logs |

### Query (requires any authenticated user JWT)
| Method | Endpoint | Description |
|--------|----------|-------------|
| POST | `/query/` | Submit a question (retrieval only for now) |
| GET | `/query/history` | User's own query history |

## Quick Test Flow

```bash
# 1. Login as admin
curl -X POST http://localhost:8080/auth/login \
  -H "Content-Type: application/json" \
  -d '{"username": "admin", "password": "<your-admin-password>"}'
# → Copy the access_token

# 2. Upload a document to HR department (dept_id=1)
curl -X POST http://localhost:8080/admin/upload \
  -H "Authorization: Bearer YOUR_TOKEN" \
  -F "file=@test_document.pdf" \
  -F "dept_id=1"

# 3. Create an HR employee
curl -X POST http://localhost:8080/admin/users \
  -H "Authorization: Bearer YOUR_TOKEN" \
  -H "Content-Type: application/json" \
  -d '{"username": "hr_user", "password": "<your-user-password>", "dept_id": 1, "role": "employee"}'

# 4. Login as HR employee and query
curl -X POST http://localhost:8080/auth/login \
  -H "Content-Type: application/json" \
  -d '{"username": "hr_user", "password": "<your-user-password>"}'

curl -X POST http://localhost:8080/query/ \
  -H "Authorization: Bearer HR_USER_TOKEN" \
  -H "Content-Type: application/json" \
  -d '{"query_text": "What is the leave policy?"}'
# → Only searches HR documents, never Finance/IT/Legal
```

## Project Structure

```
docscope/
├── docker-compose.yml
├── .env.example
├── README.md
└── backend/
    ├── Dockerfile
    ├── requirements.txt
    ├── main.py              ← App entry point + startup seeding
    ├── config.py             ← Environment config
    ├── database.py           ← SQLAlchemy engine + session
    ├── models/
    │   └── models.py         ← All 7 database tables
    ├── schemas/
    │   └── schemas.py        ← Pydantic request/response models
    ├── auth/
    │   ├── jwt_handler.py    ← Token create/verify
    │   └── dependencies.py   ← get_current_user, require_admin
    ├── routes/
    │   ├── auth.py           ← POST /auth/login
    │   ├── admin.py          ← All admin endpoints
    │   └── query.py          ← Query + history endpoints
    ├── services/
    │   ├── document_processor.py  ← Text cleaning + chunking
    │   ├── embedding_service.py   ← all-MiniLM-L6-v2 embeddings
    │   └── chromadb_service.py    ← ChromaDB CRUD operations
    └── utils/
        └── ocr.py            ← PDF/image text extraction + OCR
```

## What's Next

- **Module 2:** Wire up Ollama (LLaMA/Mistral) for answer generation + hybrid search (BM25 + semantic)
- **Module 3:** DistilBERT injection classifier + risk scoring + behavioral alerting
- **Module 4:** Hallucination detection + admin dashboard UI + Docker packaging
