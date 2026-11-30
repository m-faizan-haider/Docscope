from pydantic_settings import BaseSettings
from functools import lru_cache


class Settings(BaseSettings):
    # Database
    database_url: str = "postgresql://docscope:change-me@db:5432/docscope_db"

    # JWT
    jwt_secret_key: str = ""
    jwt_algorithm: str = "HS256"
    jwt_expiration_minutes: int = 480
    jwt_refresh_expiration_days: int = 7

    # ChromaDB
    chroma_host: str = "chromadb"
    chroma_port: int = 8000

    # Ollama (Module 2)
    ollama_url: str = "http://ollama:11434"

    # App
    app_host: str = "0.0.0.0"
    app_port: int = 8080
    debug: bool = True

    # Upload
    upload_dir: str = "uploads"
    max_file_size_mb: int = 50

    # Chunking
    chunk_size: int = 250
    chunk_overlap: int = 40

    # ── Email (SMTP) ──────────────────────────────────────────────────────────
    # Set these in your .env file or docker-compose environment block.
    # For Gmail: generate an App Password at myaccount.google.com/apppasswords
    # emails_enabled = False by default — works without email configured.
    smtp_host: str = "smtp.gmail.com"
    smtp_port: int = 587
    smtp_username: str = ""         # e.g. docscope.notify@gmail.com
    smtp_password: str = ""         # Gmail App Password (16-char)
    smtp_from_name: str = "DocScope"
    smtp_from_email: str = ""       # same as smtp_username usually
    emails_enabled: bool = False    # set True in .env once SMTP is configured

    # ── Owner contact (shown in registration emails) ──────────────────────────
    owner_email: str = "faizan@docscope.app"
    owner_name: str = "Faizan"
    app_base_url: str = "http://localhost:3000"   # Flutter app URL
    api_base_url: str = "http://localhost:8080"   # API URL

    # ── Deployment modes ──────────────────────────────────────────────────────
    # "self_hosted"  → approved companies get setup instructions + Docker link
    # "cloud"        → approved companies get a live tenant provisioned automatically
    # Both can be offered as options on the registration form.
    default_deployment_model: str = "self_hosted"

    # ── Redis (Celery broker + result backend) ────────────────────────────────
    redis_url: str = "redis://redis:6379/0"          # Celery task broker
    redis_result_url: str = "redis://redis:6379/1"   # Celery result backend

    # ── MinIO (S3-compatible self-hosted file storage) ────────────────────────
    # Set minio_enabled=true once MinIO is in docker-compose.
    # Falls back to local uploads/ directory when disabled.
    minio_enabled: bool = False
    minio_endpoint: str = "minio:9000"
    minio_access_key: str = ""
    minio_secret_key: str = ""
    minio_bucket: str = "docscope-files"

    class Config:
        env_file = ".env"
        extra = "allow"


@lru_cache()
def get_settings() -> Settings:
    return Settings()
