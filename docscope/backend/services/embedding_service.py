import httpx
from config import get_settings

settings = get_settings()

OLLAMA_EMBED_URL = f"{settings.ollama_url}/api/embed"
EMBEDDING_MODEL = "nomic-embed-text"


def generate_embeddings(texts: list[str], batch_size: int = 10) -> list[list[float]]:
    """
    Generate embeddings for a list of text chunks via Ollama in batches.
    Uses nomic-embed-text (274 MB, 768-dim, 8K context).
    For document chunks, prefix with "search_document: " per model spec.
    """
    if not texts:
        return []

    prefixed = [f"search_document: {t}" for t in texts]
    all_embeddings: list[list[float]] = []

    for i in range(0, len(prefixed), batch_size):
        batch = prefixed[i:i + batch_size]
        response = httpx.post(
            OLLAMA_EMBED_URL,
            json={"model": EMBEDDING_MODEL, "input": batch},
            timeout=120.0,
        )
        response.raise_for_status()
        data = response.json()
        all_embeddings.extend(data["embeddings"])

    return all_embeddings


def generate_single_embedding(text: str) -> list[float]:
    """
    Generate embedding for a single query string via Ollama.
    For queries, prefix with "search_query: " per model spec.
    """
    prefixed = f"search_query: {text}"

    response = httpx.post(
        OLLAMA_EMBED_URL,
        json={"model": EMBEDDING_MODEL, "input": [prefixed]},
        timeout=30.0,
    )
    response.raise_for_status()
    data = response.json()
    return data["embeddings"][0]
