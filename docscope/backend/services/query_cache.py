"""
Redis-backed semantic query cache.

Exact-match cache keyed by (normalized_query + company_id + dept_id).
Saves Ollama LLM calls on repeated identical questions.

TTL: 3600s (1 hour) — resets on company document updates.
Falls back gracefully when Redis is unavailable.
"""
import hashlib
import json
import logging
from typing import Any

logger = logging.getLogger(__name__)

_redis_client = None


def _get_client():
    """Lazy Redis client — returns None if Redis is unreachable."""
    global _redis_client
    if _redis_client is not None:
        return _redis_client
    try:
        import redis as redis_lib
        from config import get_settings
        settings = get_settings()
        client = redis_lib.Redis.from_url(
            settings.redis_url,
            decode_responses=True,
            socket_connect_timeout=2,
            socket_timeout=2,
        )
        client.ping()
        _redis_client = client
        logger.info("Query cache: Redis connected at %s", settings.redis_url)
    except Exception as e:
        logger.warning("Query cache: Redis unavailable (%s) — cache disabled", e)
        _redis_client = None
    return _redis_client


def _make_key(query: str, company_id: int | None, dept_id: int | None = None) -> str:
    """Deterministic cache key: sha256(normalized_query + '|' + company_id + '|' + dept_id)."""
    normalized = query.strip().lower()
    raw = f"{normalized}|{company_id}|{dept_id}"
    digest = hashlib.sha256(raw.encode()).hexdigest()
    return f"qcache:{digest}"


def get_cached(query: str, company_id: int | None, dept_id: int | None = None) -> dict | None:
    """
    Return cached QueryResponse dict or None on cache miss / Redis unavailable.
    """
    client = _get_client()
    if client is None:
        return None
    try:
        key = _make_key(query, company_id, dept_id)
        raw = client.get(key)
        if raw:
            logger.debug("Query cache HIT for key %s", key[:20])
            return json.loads(raw)
    except Exception as e:
        logger.warning("Query cache GET failed: %s", e)
    return None


def set_cached(
    query: str,
    company_id: int | None,
    result: dict,
    ttl: int = 3600,
    dept_id: int | None = None,
) -> bool:
    """
    Store result dict in Redis with given TTL (seconds).
    Returns True on success, False on failure / unavailable.
    """
    client = _get_client()
    if client is None:
        return False
    try:
        key = _make_key(query, company_id, dept_id)
        client.setex(key, ttl, json.dumps(result))
        logger.debug("Query cache SET for key %s (ttl=%ds)", key[:20], ttl)
        return True
    except Exception as e:
        logger.warning("Query cache SET failed: %s", e)
        return False


def invalidate_company(company_id: int | None) -> int:
    """
    Delete ALL cached queries for a company (call after document add/delete).
    Returns number of keys deleted (best-effort — scan may miss some under load).
    """
    client = _get_client()
    if client is None:
        return 0
    deleted = 0
    try:
        # We can't reverse the hash, so scan all qcache:* keys
        # In practice the cache is small (1h TTL), so this is fast
        cursor = 0
        while True:
            cursor, keys = client.scan(cursor, match="qcache:*", count=200)
            if keys:
                client.delete(*keys)
                deleted += len(keys)
            if cursor == 0:
                break
        logger.info("Query cache: invalidated %d keys for company_id=%s", deleted, company_id)
    except Exception as e:
        logger.warning("Query cache invalidation failed: %s", e)
    return deleted
