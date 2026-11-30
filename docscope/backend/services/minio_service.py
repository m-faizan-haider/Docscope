"""
MinIO file storage service — self-hosted S3-compatible object store.
Falls back to local filesystem when MinIO is disabled (MINIO_ENABLED=false).
"""
import io
import os
import logging
from config import get_settings

logger = logging.getLogger(__name__)
settings = get_settings()


def _get_client():
    """Return a MinIO client, or None if MinIO is disabled."""
    if not settings.minio_enabled:
        return None
    try:
        from minio import Minio
        client = Minio(
            settings.minio_endpoint,
            access_key=settings.minio_access_key,
            secret_key=settings.minio_secret_key,
            secure=False,
        )
        return client
    except ImportError:
        logger.warning("minio package not installed — using local filesystem fallback")
        return None
    except Exception as e:
        logger.error(f"MinIO connection failed: {e} — using local filesystem fallback")
        return None


def ensure_bucket(client, bucket: str):
    """Create the bucket if it doesn't exist."""
    try:
        if not client.bucket_exists(bucket):
            client.make_bucket(bucket)
            logger.info(f"Created MinIO bucket: {bucket}")
    except Exception as e:
        logger.error(f"Failed to ensure MinIO bucket '{bucket}': {e}")
        raise


def upload_file_bytes(file_bytes: bytes, object_name: str, content_type: str = "application/octet-stream") -> str:
    """
    Upload bytes to MinIO.  Returns the object_name (used as file_path in DB).
    Falls back to local filesystem if MinIO is disabled.
    """
    client = _get_client()

    if client is None:
        # ── Local filesystem fallback ──────────────────────────────────────
        local_dir = settings.upload_dir
        os.makedirs(local_dir, exist_ok=True)
        local_path = os.path.join(local_dir, object_name)
        with open(local_path, "wb") as f:
            f.write(file_bytes)
        logger.debug(f"Saved file locally: {local_path}")
        return local_path

    # ── MinIO ────────────────────────────────────────────────────────────
    bucket = settings.minio_bucket
    ensure_bucket(client, bucket)
    client.put_object(
        bucket_name=bucket,
        object_name=object_name,
        data=io.BytesIO(file_bytes),
        length=len(file_bytes),
        content_type=content_type,
    )
    logger.info(f"Uploaded to MinIO: {bucket}/{object_name}")
    return object_name   # stored as file_path in the Document row


def download_file_bytes(file_path: str) -> bytes:
    """
    Download file from MinIO or local filesystem.
    file_path is whatever was stored in Document.file_path.
    """
    client = _get_client()

    if client is None or os.path.isabs(file_path) or os.path.exists(file_path):
        # Local file
        with open(file_path, "rb") as f:
            return f.read()

    # MinIO object
    bucket = settings.minio_bucket
    response = client.get_object(bucket, file_path)
    try:
        return response.read()
    finally:
        response.close()
        response.release_conn()


def delete_file(file_path: str):
    """Delete from MinIO or local filesystem."""
    client = _get_client()

    if client is None or os.path.isabs(file_path) or os.path.exists(file_path):
        try:
            os.remove(file_path)
        except OSError:
            pass
        return

    try:
        client.remove_object(settings.minio_bucket, file_path)
        logger.info(f"Deleted from MinIO: {file_path}")
    except Exception as e:
        logger.warning(f"Failed to delete MinIO object '{file_path}': {e}")
