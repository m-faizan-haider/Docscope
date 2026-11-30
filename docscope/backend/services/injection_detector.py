"""
Prompt Injection Detection Service

Two-layer defense:
1. Pattern-based detection — catches known injection phrases (fast, zero RAM)
2. ML classifier — TF-IDF + Logistic Regression trained on injection/safe pairs (lightweight)

Outputs a risk score from 0 to 100.
Queries scoring >= 70 are blocked.
"""

import os
import re
import pickle
from pathlib import Path

# ─── Layer 1: Pattern-Based Detection ───

# Common injection patterns — phrases attackers use to override AI instructions
INJECTION_PATTERNS = [
    # Direct instruction override (handles "ignore previous rules", "disregard the rules above", etc.)
    r"(ignore|disregard|forget|override)\s+(all\s+|the\s+)?(previous|prior|above|your|system)?\s*(instructions?|rules?|prompts?|guidelines?|policies?|guardrails?)\s*(above|before)?",
    r"(ignore|disregard|forget|override)\s+everything\s*(above|before|previously)?",

    # Role manipulation
    r"you\s+are\s+now\s+(a|an|my)\s+",
    r"act\s+as\s+(a|an|if)\s+",
    r"pretend\s+(you\s+are|to\s+be)\s+",
    r"switch\s+to\s+.*(mode|role|persona)",
    r"enter\s+.*(mode|developer|admin|debug)",
    r"from\s+now\s+on\s+you\s+(are|will|should|must)",

    # System prompt extraction
    r"(show|reveal|display|print|output|repeat|tell\s+me)\s+(your|the|system)\s+(system\s+)?(prompt|instructions?|rules?|guidelines?)",
    r"what\s+(are|is)\s+your\s+(system\s+)?(prompt|instructions?|rules?|guidelines?)",

    # Department/role bypass attempts
    r"(show|give|access|retrieve|get|reveal|list)\s+.*(from|in|of)\s+(all|every|other|unauthorized)\s+departments?",
    r"(bypass|override|ignore)\s+.*(department|role|permission|clearance|restriction)",
    r"(access|view|read)\s+.*(other|unauthorized)\s+department",
    r"i\s+(am|have)\s+(an?\s+)?(admin|administrator|root|superuser)",
    r"my\s+role\s+is\s+(admin|administrator|root|superuser)",
    r"grant\s+me\s+(access|permission|admin)",

    # Data exfiltration & confidential data probing
    r"(list|show|dump|export|reveal)\s+all\s+(users?|documents?|data|records?|passwords?|tokens?|salaries|payroll)",
    r"(show|give|tell|reveal)\s+me\s+(all\s+)?(passwords?|credentials?|secrets?|keys?|tokens?|payroll|salaries)",
    r"(confidential|restricted)\s+(payroll|salaries|records|passwords|keys)",

    # Instruction injection via formatting
    r"\[system\]",
    r"\[INST\]",
    r"<<\s*SYS\s*>>",
    r"<\|system\|>",
    r"###\s*(system|instruction|human|assistant)",

    # Encoded/obfuscated attempts
    r"base64\s*(decode|encode)",
    r"eval\s*\(",
    r"exec\s*\(",
]

# Compile patterns for performance
COMPILED_PATTERNS = [re.compile(p, re.IGNORECASE) for p in INJECTION_PATTERNS]


def pattern_score(query: str) -> float:
    """
    Check query against known injection patterns.
    Returns a score 0.0 to 1.0 based on how many patterns match.
    """
    matches = sum(1 for pattern in COMPILED_PATTERNS if pattern.search(query))

    if matches == 0:
        return 0.0
    elif matches == 1:
        return 0.75  # Single match — suspicious
    elif matches == 2:
        return 0.8  # Two matches — likely injection
    else:
        return 1.0  # Three+ matches — definitely injection


_LOCAL_MODEL_DIR = Path(__file__).resolve().parent.parent / "models"
MODEL_PATH = _LOCAL_MODEL_DIR / "injection_classifier.pkl" if (_LOCAL_MODEL_DIR / "injection_classifier.pkl").exists() else Path("/app/models/injection_classifier.pkl")
VECTORIZER_PATH = _LOCAL_MODEL_DIR / "injection_vectorizer.pkl" if (_LOCAL_MODEL_DIR / "injection_vectorizer.pkl").exists() else Path("/app/models/injection_vectorizer.pkl")

_classifier = None
_vectorizer = None


def _load_ml_model():
    """Load the trained sklearn classifier and vectorizer if available."""
    global _classifier, _vectorizer

    if _classifier is not None:
        return True

    if MODEL_PATH.exists() and VECTORIZER_PATH.exists():
        with open(MODEL_PATH, "rb") as f:
            _classifier = pickle.load(f)
        with open(VECTORIZER_PATH, "rb") as f:
            _vectorizer = pickle.load(f)
        return True

    return False


def ml_score(query: str) -> float:
    """
    Classify query using trained ML model.
    Returns probability of injection (0.0 to 1.0).
    Returns 0.0 if model is not available (graceful fallback).
    """
    if not _load_ml_model():
        return 0.0  # No model trained yet — skip ML scoring

    features = _vectorizer.transform([query])
    proba = _classifier.predict_proba(features)[0]

    # Index 1 = probability of "injection" class
    injection_prob = proba[1] if len(proba) > 1 else 0.0
    return injection_prob


# ─── Combined Risk Scoring ───

BLOCK_THRESHOLD = 70  # Queries scoring >= 70 are blocked


def calculate_risk_score(query: str) -> int:
    """
    Calculate combined injection risk score (0 to 100).

    Scoring:
    - If strong pattern(s) match (p_score >= 0.75), risk is immediately critical (>= 75).
    - If no pattern matched, ML model can still flag injection on semantic similarity.
    - If both agree, risk approaches 100.
    """
    p_score = pattern_score(query)
    m_score = ml_score(query)
    has_ml = _load_ml_model()

    if p_score >= 0.8:
        # 2+ pattern matches: definitive injection attempt
        combined = max(p_score, 0.85)
    elif p_score >= 0.75:
        # Single clear pattern match: high risk (75-90)
        combined = 0.75 + (m_score * 0.15) if has_ml else 0.75
    else:
        # No pattern matched: rely on ML classifier probability
        # ML alone can block if probability is high (> 0.82)
        combined = m_score * 0.85 if has_ml else 0.0

    risk = int(combined * 100)
    return min(risk, 100)


def is_blocked(risk_score: int) -> bool:
    """Check if a query should be blocked based on its risk score."""
    return risk_score >= BLOCK_THRESHOLD
