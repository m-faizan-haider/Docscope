import os
import pdfplumber
import pytesseract
from pdf2image import convert_from_path

# Minimum average Tesseract word confidence (0–100).
# Pages below this are considered too low-quality to index reliably.
# Tesseract confidence ~60 corresponds to roughly readable scan quality.
OCR_CONFIDENCE_THRESHOLD = 55


def extract_text_from_pdf(file_path: str) -> str:
    """
    Extract text from a PDF file.
    Uses pdfplumber first (fast, for text-based PDFs).
    Falls back to OCR via Tesseract if pdfplumber returns empty text.
    """
    text = _try_pdfplumber(file_path)

    if text.strip():
        return text

    # pdfplumber returned nothing — likely a scanned PDF
    return _try_ocr(file_path)


def extract_text_from_image(file_path: str) -> str:
    """Extract text from an image file using Tesseract OCR with confidence gate."""
    return _ocr_with_confidence_check(file_path)


def extract_text_from_txt(file_path: str) -> str:
    """Read a plain text file (also handles .md — markdown is plain text)."""
    with open(file_path, "r", encoding="utf-8", errors="ignore") as f:
        return f.read()


def extract_text_from_csv(file_path: str) -> str:
    """
    Convert CSV rows into human-readable text for chunking.
    Each row becomes a line of "column: value | column: value" pairs,
    which the LLM can read naturally.
    """
    import csv
    rows = []
    with open(file_path, "r", encoding="utf-8", errors="ignore") as f:
        reader = csv.DictReader(f)
        for row in reader:
            row_text = " | ".join(
                f"{k.strip()}: {v.strip()}"
                for k, v in row.items()
                if v and v.strip()
            )
            if row_text:
                rows.append(row_text)
    return "\n".join(rows)


def extract_text_from_docx(file_path: str) -> str:
    """
    Extract text from a Microsoft Word .docx file.
    Reads paragraphs in document order. Tables are not extracted.
    """
    from docx import Document as DocxDocument
    doc = DocxDocument(file_path)
    paragraphs = [p.text.strip() for p in doc.paragraphs if p.text.strip()]
    return "\n\n".join(paragraphs)


def extract_text(file_path: str) -> str:
    """
    Router: detect file type and extract text accordingly.
    Supports: .pdf, .txt, .md, .csv, .docx, .png, .jpg, .jpeg, .tiff, .bmp
    """
    ext = os.path.splitext(file_path)[1].lower()

    if ext == ".pdf":
        return extract_text_from_pdf(file_path)
    elif ext in (".txt", ".md"):          # markdown is plain text
        return extract_text_from_txt(file_path)
    elif ext == ".csv":
        return extract_text_from_csv(file_path)
    elif ext == ".docx":
        return extract_text_from_docx(file_path)
    elif ext in (".png", ".jpg", ".jpeg", ".tiff", ".bmp"):
        return extract_text_from_image(file_path)
    else:
        raise ValueError(f"Unsupported file type: {ext}")


# ─── Internal helpers ───

def _try_pdfplumber(file_path: str) -> str:
    """Extract text using pdfplumber (works for text-based PDFs)."""
    text_parts = []
    with pdfplumber.open(file_path) as pdf:
        for page in pdf.pages:
            page_text = page.extract_text()
            if page_text:
                text_parts.append(page_text)
    return "\n\n".join(text_parts)


def _try_ocr(file_path: str) -> str:
    """Convert PDF pages to images, then OCR each page with confidence gate."""
    images = convert_from_path(file_path, dpi=300)
    text_parts = []
    for img in images:
        page_text = _ocr_with_confidence_check(img)
        if page_text.strip():
            text_parts.append(page_text)
    return "\n\n".join(text_parts)


def _ocr_with_confidence_check(image) -> str:
    """
    Run Tesseract OCR and reject low-confidence output.

    Tesseract's `image_to_data` returns per-word confidence scores (0-100).
    If the average confidence across all recognised words is below
    OCR_CONFIDENCE_THRESHOLD, the scan is too blurry/skewed to be useful.
    We raise a ValueError so the upload pipeline reports a clear error
    instead of silently indexing garbage text.
    """
    import pandas as pd
    data = pytesseract.image_to_data(image, lang="eng", output_type=pytesseract.Output.DATAFRAME)

    # Keep only rows where Tesseract recognised actual text (conf > 0)
    words = data[(data["conf"] > 0) & (data["text"].str.strip().str.len() > 0)]

    if words.empty:
        raise ValueError(
            "OCR produced no recognisable text. "
            "The image may be blank, too dark, or at an unsupported angle."
        )

    avg_conf = words["conf"].mean()
    if avg_conf < OCR_CONFIDENCE_THRESHOLD:
        raise ValueError(
            f"OCR confidence too low ({avg_conf:.1f}/100, minimum {OCR_CONFIDENCE_THRESHOLD}). "
            f"Please upload a clearer scan or a text-based PDF."
        )

    # Return the recognised text
    text = pytesseract.image_to_string(image, lang="eng")
    return text
