import chromadb
from functools import lru_cache
from config import get_settings

settings = get_settings()


@lru_cache(maxsize=1)
def _get_client() -> chromadb.HttpClient:
    """Connect to the ChromaDB server."""
    return chromadb.HttpClient(
        host=settings.chroma_host,
        port=settings.chroma_port,
    )


def get_or_create_collection(collection_name: str):
    """Get or create a ChromaDB collection for a department."""
    client = _get_client()
    return client.get_or_create_collection(
        name=collection_name,
        metadata={"hnsw:space": "cosine"},
    )


def add_chunks_to_collection(
    collection_name: str,
    doc_id: int,
    chunks: list[str],
    embeddings: list[list[float]],
) -> int:
    """
    Store document chunks + embeddings in the department's collection.
    Each chunk gets a unique ID: doc_{doc_id}_chunk_{i}
    Returns the number of chunks stored.
    """
    collection = get_or_create_collection(collection_name)

    ids = [f"doc_{doc_id}_chunk_{i}" for i in range(len(chunks))]
    metadatas = [{"doc_id": doc_id, "chunk_index": i} for i in range(len(chunks))]

    collection.add(
        ids=ids,
        documents=chunks,
        embeddings=embeddings,
        metadatas=metadatas,
    )

    return len(chunks)


def search_collection(
    collection_name: str,
    query_embedding: list[float],
    top_k: int = 5,
    where: dict | None = None,
) -> dict:
    """
    Search a department's collection by query embedding.
    Returns top_k most similar chunks.
    Used in Module 2 for RAG retrieval.
    """
    collection = get_or_create_collection(collection_name)

    query_kwargs = {
        "query_embeddings": [query_embedding],
        "n_results": top_k,
        "include": ["documents", "metadatas", "distances"],
    }
    if where:
        query_kwargs["where"] = where

    results = collection.query(**query_kwargs)

    return results


def delete_document_chunks(collection_name: str, doc_id: int):
    """Remove all chunks for a specific document from a collection."""
    collection = get_or_create_collection(collection_name)

    # Get all chunk IDs for this document
    # ChromaDB doesn't support metadata-based delete directly,
    # so we query first then delete by IDs
    results = collection.get(
        where={"doc_id": doc_id},
        include=[],
    )

    if results["ids"]:
        collection.delete(ids=results["ids"])


def get_collection_count(collection_name: str) -> int:
    """Get the number of chunks in a collection."""
    try:
        collection = get_or_create_collection(collection_name)
        return collection.count()
    except Exception:
        return 0


def get_document_chunks(collection_name: str, doc_id: int) -> list[dict]:
    """Retrieve all chunks for a document, ordered by chunk_index."""
    collection = get_or_create_collection(collection_name)
    results = collection.get(
        where={"doc_id": doc_id},
        include=["documents", "metadatas"],
    )
    if not results or not results.get("ids"):
        return []

    chunks = []
    ids = results["ids"]
    docs = results["documents"]
    metas = results.get("metadatas") or [{} for _ in ids]

    for i in range(len(ids)):
        meta = metas[i] if metas[i] else {}
        chunks.append({
            "chunk_id": ids[i],
            "text": docs[i],
            "doc_id": meta.get("doc_id", doc_id),
            "chunk_index": meta.get("chunk_index", 0),
        })

    chunks.sort(key=lambda x: x["chunk_index"])
    return chunks
