import re
from config import get_settings

settings = get_settings()


def clean_text(text: str) -> str:
    """Clean extracted text: normalize whitespace, remove junk characters."""
    # Collapse multiple newlines
    text = re.sub(r"\n{3,}", "\n\n", text)
    # Collapse multiple spaces
    text = re.sub(r" {2,}", " ", text)
    # Remove non-printable characters (keep newlines and tabs)
    text = re.sub(r"[^\S\n\t]+", " ", text)
    return text.strip()


def chunk_text(text: str, chunk_size: int = None, overlap: int = None) -> list[str]:
    """
    Split text into overlapping chunks by approximate word count.

    Each chunk is roughly `chunk_size` words with `overlap` words
    carried over from the previous chunk for context continuity.
    """
    if chunk_size is None:
        chunk_size = settings.chunk_size
    if overlap is None:
        overlap = settings.chunk_overlap

    # Split into paragraphs first to preserve natural boundaries
    paragraphs = [p.strip() for p in text.split("\n\n") if p.strip()]

    chunks = []
    current_chunk_words = []
    current_word_count = 0

    for para in paragraphs:
        para_words = para.split()
        para_word_count = len(para_words)

        # If adding this paragraph exceeds chunk_size, save current and start new
        if current_word_count + para_word_count > chunk_size and current_chunk_words:
            chunk_text_str = " ".join(current_chunk_words)
            chunks.append(chunk_text_str)

            # Carry over the last `overlap` words for context
            if overlap > 0:
                current_chunk_words = current_chunk_words[-overlap:]
                current_word_count = len(current_chunk_words)
            else:
                current_chunk_words = []
                current_word_count = 0

        current_chunk_words.extend(para_words)
        current_word_count += para_word_count

    # Don't forget the last chunk
    if current_chunk_words:
        chunks.append(" ".join(current_chunk_words))

    return chunks


def process_document(raw_text: str) -> list[str]:
    """Full pipeline: clean text → chunk into pieces."""
    cleaned = clean_text(raw_text)

    if not cleaned:
        return []

    return chunk_text(cleaned)
