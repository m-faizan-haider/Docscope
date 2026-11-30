"""
Module 4 — Hallucination Detection via Faithfulness Scoring
Uses nomic-embed-text (already loaded in Ollama) to compare
each sentence of the AI answer against the source chunks.
"""

import httpx
import math
import re
from typing import List, Dict, Any

from config import get_settings

settings = get_settings()
OLLAMA_URL = settings.ollama_url
EMBED_MODEL = "nomic-embed-text"
FAITHFULNESS_THRESHOLD = 0.6  # below this = flagged as potentially hallucinated


# ── helpers ──────────────────────────────────────────────────────

def split_sentences(text: str) -> List[str]:
    """Split text into sentences. Handles common abbreviations."""
    # Split on period, exclamation, question mark followed by space or end
    parts = re.split(r'(?<=[.!?])\s+', text.strip())
    # Filter out tiny fragments (less than 5 words)
    sentences = [s.strip() for s in parts if len(s.strip().split()) >= 3]
    # If splitting produced nothing useful, treat whole text as one sentence
    if not sentences:
        sentences = [text.strip()]
    return sentences


def cosine_similarity(vec_a: List[float], vec_b: List[float]) -> float:
    """Compute cosine similarity between two vectors."""
    dot = sum(a * b for a, b in zip(vec_a, vec_b))
    mag_a = math.sqrt(sum(a * a for a in vec_a))
    mag_b = math.sqrt(sum(b * b for b in vec_b))
    if mag_a == 0 or mag_b == 0:
        return 0.0
    return dot / (mag_a * mag_b)


async def get_embeddings(texts: list[str]) -> list[list[float]]:
    """
    Get embeddings for a list of texts in a SINGLE Ollama API call.
    Previously called Ollama once per text sequentially — for 5 sentences + 3 chunks
    that was 8 round trips. Now it's 1 call regardless of batch size.
    """
    if not texts:
        return []
    async with httpx.AsyncClient(timeout=120.0) as client:
        resp = await client.post(
            f"{OLLAMA_URL}/api/embed",
            json={
                "model": EMBED_MODEL,
                "input": [f"search_document: {t}" for t in texts],
            }
        )
        resp.raise_for_status()
        data = resp.json()
        embeddings = data.get("embeddings", [])
        # Safety: pad with zero vectors if the response is short
        if len(embeddings) < len(texts):
            embeddings += [[0.0] * 768] * (len(texts) - len(embeddings))
        return embeddings


# ── main scorer ──────────────────────────────────────────────────

async def score_faithfulness(
    answer: str,
    source_chunks: List[str]
) -> Dict[str, Any]:
    """
    Score how faithful the AI answer is to the source chunks.

    Steps:
      1. Split answer into sentences
      2. Embed each sentence and each source chunk
      3. For each sentence, find its best cosine similarity to any chunk
      4. Faithfulness = average of those best similarities

    Returns:
      {
        "score": float (0-1, higher = more faithful),
        "is_flagged": bool (True if below threshold),
        "sentence_scores": [{"sentence": str, "best_score": float}, ...],
        "threshold": float
      }
    """
    # Edge cases
    if not answer or not answer.strip():
        return {
            "score": 0.0,
            "is_flagged": True,
            "sentence_scores": [],
            "threshold": FAITHFULNESS_THRESHOLD
        }

    if not source_chunks:
        return {
            "score": 0.0,
            "is_flagged": True,
            "sentence_scores": [],
            "threshold": FAITHFULNESS_THRESHOLD
        }

    try:
        sentences = split_sentences(answer)

        # Embed everything in one batch
        all_texts = sentences + source_chunks
        all_embeddings = await get_embeddings(all_texts)

        sentence_embeddings = all_embeddings[:len(sentences)]
        chunk_embeddings = all_embeddings[len(sentences):]

        # Score each sentence against all chunks
        sentence_scores = []
        for i, sent in enumerate(sentences):
            best_sim = 0.0
            for j in range(len(chunk_embeddings)):
                sim = cosine_similarity(sentence_embeddings[i], chunk_embeddings[j])
                if sim > best_sim:
                    best_sim = sim
            sentence_scores.append({
                "sentence": sent[:100],  # truncate for logging
                "best_score": round(best_sim, 4)
            })

        # Overall faithfulness = average of best similarities
        if sentence_scores:
            avg_score = sum(s["best_score"] for s in sentence_scores) / len(sentence_scores)
        else:
            avg_score = 0.0

        return {
            "score": round(avg_score, 4),
            "is_flagged": avg_score < FAITHFULNESS_THRESHOLD,
            "sentence_scores": sentence_scores,
            "threshold": FAITHFULNESS_THRESHOLD
        }

    except Exception as e:
        # If embedding fails, return 0 but don't block the response
        print(f"[Hallucination Detector] Error: {e}")
        return {
            "score": 0.0,
            "is_flagged": False,  # don't block on detector failure
            "sentence_scores": [],
            "threshold": FAITHFULNESS_THRESHOLD,
            "error": str(e)
        }
