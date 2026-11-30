"""
Hybrid Retriever — combines ChromaDB semantic search with BM25 keyword search.

How it works:
1. Semantic search: ChromaDB HNSW index narrows candidates to a manageable pool (RAM-safe).
2. BM25 keyword search: exact/partial word matching over ONLY the semantic candidate pool.
3. Reciprocal Rank Fusion (RRF): merges both ranked lists into one final ranking.

Why hybrid? Semantic search finds "vacation policy" when you ask about "time off".
BM25 finds documents mentioning the exact phrase "Form 17-B" that semantic search might miss.
Together they're 30-40% more accurate than either alone.

Memory design (two-phase approach):
- OLD approach: load ALL chunks into RAM for BM25 → OOM risk on large collections.
- NEW approach: semantic search fetches a bounded candidate pool (BM25_CANDIDATE_POOL
  chunks max). BM25 then re-ranks only those candidates. This caps RAM usage regardless
  of collection size while preserving recall quality.
"""

from rank_bm25 import BM25Okapi
import re
from services.chromadb_service import get_or_create_collection, search_collection
from services.embedding_service import generate_single_embedding

# Maximum number of chunks loaded into RAM for BM25 re-ranking.
# Semantic ANN search pre-filters the collection to this pool size.
# Keeps memory bounded even for departments with 100k+ chunks.
BM25_CANDIDATE_POOL = 200

# Cosine distance cutoff (Chroma cosine distance = 1 - cosine similarity).
# Chunks with distance > 0.65 and zero BM25 keyword matches are discarded
# as irrelevant noise, allowing the "No relevant documents found" path to trigger.
RELEVANCE_DISTANCE_THRESHOLD = 0.65


def hybrid_search(
    collection_name: str,
    query_text: str,
    top_k: int = 3,
    semantic_weight: float = 0.6,
    bm25_weight: float = 0.4,
) -> list[str]:
    """Return top_k chunk text strings using hybrid search."""
    items = hybrid_search_with_metadata(
        collection_name=collection_name,
        query_text=query_text,
        top_k=top_k,
        semantic_weight=semantic_weight,
        bm25_weight=bm25_weight,
    )
    return [item["text"] for item in items]


def hybrid_search_with_metadata(
    collection_name: str,
    query_text: str,
    top_k: int = 3,
    semantic_weight: float = 0.6,
    bm25_weight: float = 0.4,
    query_embedding: list[float] | None = None,  # pre-computed embedding (avoids repeat calls in loops)
    where: dict | None = None,
) -> list[dict]:
    """
    Perform hybrid retrieval returning rich chunk metadata.

    Uses a two-phase memory-safe strategy:
      Phase 1 — Semantic ANN (ChromaDB): fetch up to BM25_CANDIDATE_POOL nearest
                 neighbours using the HNSW index. This is fast and loads only a
                 bounded slice of the collection into RAM.
      Phase 2 — BM25 re-rank: run BM25 keyword scoring over ONLY those candidates.
      Phase 3 — RRF fusion: merge semantic and BM25 rankings, return top_k.

    Pass `query_embedding` when calling inside a department loop so the question
    is only embedded once regardless of how many departments are searched.

    Returns:
        List of dicts: [
            {
                "chunk_id": str,
                "text": str,
                "doc_id": int | None,
                "chunk_index": int,
                "collection_name": str,
                "rrf_score": float,   ← used for cross-department global ranking
            },
            ...
        ]
    """
    collection = get_or_create_collection(collection_name)
    total_count = collection.count()

    if total_count == 0:
        return []

    # ── Phase 1: Semantic ANN search — bounded candidate pool ──────────────
    if where and "doc_id" in where:
        matching_chunks = collection.get(where={"doc_id": where["doc_id"]}, include=[])
        doc_count = len(matching_chunks["ids"]) if matching_chunks and "ids" in matching_chunks else 0
        if doc_count == 0:
            return []
        candidate_k = min(BM25_CANDIDATE_POOL, doc_count)
    else:
        candidate_k = min(BM25_CANDIDATE_POOL, total_count)

    # Use pre-computed embedding when available; compute otherwise
    if query_embedding is None:
        query_embedding = generate_single_embedding(query_text)
    semantic_results = search_collection(
        collection_name, query_embedding, top_k=candidate_k, where=where
    )

    if not semantic_results or not semantic_results.get("ids") or not semantic_results["ids"][0]:
        return []

    # Unpack the semantic candidate pool
    candidate_ids   = semantic_results["ids"][0]
    candidate_texts = semantic_results["documents"][0]
    candidate_metas = semantic_results.get("metadatas", [[]])[0]
    candidate_dists = semantic_results.get("distances", [[]])[0]
    if not candidate_metas:
        candidate_metas = [{} for _ in candidate_ids]
    if not candidate_dists:
        candidate_dists = [0.0 for _ in candidate_ids]

    dist_map = {
        candidate_ids[i]: candidate_dists[i] if i < len(candidate_dists) else 1.0
        for i in range(len(candidate_ids))
    }

    # ── Phase 2: BM25 keyword re-ranking over candidate pool only ──────────
    bm25_rankings = _bm25_search(candidate_ids, candidate_texts, query_text)

    # Filter out irrelevant chunks: keep only those with distance <= threshold OR a positive BM25 keyword match
    qualified_ids = [
        doc_id for doc_id in candidate_ids
        if dist_map.get(doc_id, 1.0) <= RELEVANCE_DISTANCE_THRESHOLD or doc_id in bm25_rankings
    ]

    if not qualified_ids:
        return []

    # Build semantic rank map for qualified candidates (rank 0 = best semantic match)
    semantic_rankings: dict[str, int] = {
        doc_id: rank for rank, doc_id in enumerate(qualified_ids)
    }

    # ── Phase 3: Reciprocal Rank Fusion ────────────────────────────────────
    rrf_scores = _reciprocal_rank_fusion(
        all_ids=qualified_ids,
        semantic_rankings=semantic_rankings,
        bm25_rankings=bm25_rankings,
        semantic_weight=semantic_weight,
        bm25_weight=bm25_weight,
    )

    # Sort by RRF score descending
    sorted_ids = sorted(rrf_scores.keys(), key=lambda x: rrf_scores[x], reverse=True)

    # Build lookup map from candidate pool
    id_to_item = {
        candidate_ids[i]: {
            "chunk_id":        candidate_ids[i],
            "text":            candidate_texts[i],
            "doc_id":          candidate_metas[i].get("doc_id") if candidate_metas[i] else None,
            "chunk_index":     candidate_metas[i].get("chunk_index", 0) if candidate_metas[i] else 0,
            "collection_name": collection_name,
            "rrf_score":       rrf_scores.get(candidate_ids[i], 0.0),
        }
        for i in range(len(candidate_ids))
    }

    # Deduplicate by content and return top_k
    unique_items: list[dict] = []
    seen_texts: set[str] = set()
    for doc_id in sorted_ids:
        if doc_id in id_to_item:
            item = id_to_item[doc_id]
            norm_key = " ".join(item["text"].strip().lower().split()[:25])
            if norm_key not in seen_texts:
                seen_texts.add(norm_key)
                unique_items.append(item)
                if len(unique_items) >= top_k:
                    break

    return unique_items


def _bm25_search(
    doc_ids: list[str],
    doc_texts: list[str],
    query: str,
) -> dict[str, int]:
    """
    Run BM25 keyword search over document chunks.
    Returns a dict of {doc_id: rank} (0 = best match).
    Uses regex word tokenisation so punctuation like "policy?" correctly
    matches the token "policy" — previously .split() left trailing punctuation
    attached to words, breaking BM25 matching.
    """
    tokenized_docs  = [re.findall(r"\w+", doc.lower()) for doc in doc_texts]
    tokenized_query = re.findall(r"\w+", query.lower())

    bm25 = BM25Okapi(tokenized_docs)
    scores = bm25.get_scores(tokenized_query)

    # Rank only documents that have a positive BM25 keyword score (highest first)
    scored_pairs = [(doc_id, score) for doc_id, score in zip(doc_ids, scores) if score > 0]
    scored_pairs.sort(key=lambda x: x[1], reverse=True)

    return {doc_id: rank for rank, (doc_id, _) in enumerate(scored_pairs)}


def _reciprocal_rank_fusion(
    all_ids: list[str],
    semantic_rankings: dict[str, int],
    bm25_rankings: dict[str, int],
    semantic_weight: float = 0.6,
    bm25_weight: float = 0.4,
    k: int = 60,
) -> dict[str, float]:
    """
    Reciprocal Rank Fusion (RRF) — merges two ranked lists.

    RRF score = weight * (1 / (k + rank))

    Documents that appear high in BOTH lists get the highest combined score.
    k=60 is the standard constant from the original RRF paper.
    """
    rrf_scores = {}

    for doc_id in set(list(semantic_rankings.keys()) + list(bm25_rankings.keys())):
        score = 0.0

        if doc_id in semantic_rankings:
            score += semantic_weight * (1.0 / (k + semantic_rankings[doc_id]))

        if doc_id in bm25_rankings:
            score += bm25_weight * (1.0 / (k + bm25_rankings[doc_id]))

        rrf_scores[doc_id] = score

    return rrf_scores
