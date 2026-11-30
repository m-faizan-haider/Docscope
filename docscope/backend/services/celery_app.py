"""
Celery application factory.
Broker  : Redis  (redis://redis:6379/0)
Backend : Redis  (redis://redis:6379/1)
"""
from celery import Celery
from config import get_settings

settings = get_settings()

celery_app = Celery(
    "docscope",
    broker=settings.redis_url,
    backend=settings.redis_result_url,
    include=["services.tasks"],
)

celery_app.conf.update(
    task_serializer="json",
    result_serializer="json",
    accept_content=["json"],
    timezone="UTC",
    enable_utc=True,
    # Retry failed tasks up to 3 times with exponential backoff
    task_acks_late=True,
    task_reject_on_worker_lost=True,
    # Result expiry: keep results for 24 hours
    result_expires=86400,
    # Worker concurrency: 2 (CPU-bound OCR + embedding)
    worker_concurrency=2,
    worker_prefetch_multiplier=1,
)
