import base64
import json
import hmac
import hashlib
import os
from datetime import datetime, timedelta
from typing import Optional

# Master cryptographic signing secret for DocScope offline enterprise licenses
# Set via DOCSCOPE_LICENSE_SECRET in .env
MASTER_SECRET = os.getenv("DOCSCOPE_LICENSE_SECRET", "change-me")


def generate_license_key(
    company_name: str,
    plan_tier: str = "enterprise",
    days_valid: int = 365,
    max_docs: int = 1000,
    max_users: int = 50,
    license_id: Optional[str] = None,
) -> str:
    """
    Generate an offline cryptographic license key for a customer.
    The payload is signed with HMAC-SHA256 to prevent tampering.
    """
    now = datetime.utcnow()
    expires_at = now + timedelta(days=days_valid)

    payload = {
        "lic_id": license_id or f"LIC-{int(now.timestamp())}",
        "company": company_name.strip(),
        "tier": plan_tier.lower(),
        "max_docs": max_docs,
        "max_users": max_users,
        "issued_at": now.strftime("%Y-%m-%d"),
        "expires_at": expires_at.strftime("%Y-%m-%d"),
        "air_gapped": True,
    }

    # Encode payload to base64
    payload_json = json.dumps(payload, separators=(',', ':'), sort_keys=True)
    payload_b64 = base64.urlsafe_b64encode(payload_json.encode('utf-8')).decode('utf-8').rstrip('=')

    # Compute HMAC-SHA256 signature
    sig = hmac.new(MASTER_SECRET.encode('utf-8'), payload_b64.encode('utf-8'), hashlib.sha256).hexdigest()[:24]

    return f"DOCSCOPE-{payload_b64}.{sig}"


def verify_license_key(license_str: str, expected_company: Optional[str] = None) -> dict:
    """
    Verify the cryptographic signature and expiration of a license key.
    Returns:
        {
            "valid": bool,
            "error": str | None,
            "payload": dict | None,
            "days_remaining": int
        }
    """
    if not license_str or not license_str.startswith("DOCSCOPE-"):
        return {"valid": False, "error": "Invalid DocScope license format", "payload": None, "days_remaining": 0}

    body = license_str.replace("DOCSCOPE-", "")
    if "." not in body:
        return {"valid": False, "error": "Malformed license token", "payload": None, "days_remaining": 0}

    payload_b64, provided_sig = body.split(".", 1)

    # Re-compute expected signature
    expected_sig = hmac.new(MASTER_SECRET.encode('utf-8'), payload_b64.encode('utf-8'), hashlib.sha256).hexdigest()[:24]
    if not hmac.compare_digest(provided_sig, expected_sig):
        return {"valid": False, "error": "Cryptographic signature mismatch. License is counterfeit or tampered.", "payload": None, "days_remaining": 0}

    # Decode payload
    try:
        # Add padding back if necessary
        padding = 4 - (len(payload_b64) % 4)
        if padding != 4:
            payload_b64 += "=" * padding
        raw_json = base64.urlsafe_b64decode(payload_b64.encode('utf-8')).decode('utf-8')
        payload = json.loads(raw_json)
    except Exception as e:
        return {"valid": False, "error": f"Failed to decode license payload: {e}", "payload": None, "days_remaining": 0}

    # Verify company name if specified
    if expected_company and payload.get("company", "").strip().lower() != expected_company.strip().lower():
        return {
            "valid": False,
            "error": f"License issued for '{payload.get('company')}', not for '{expected_company}'",
            "payload": payload,
            "days_remaining": 0,
        }

    # Verify expiration date
    try:
        expires_at = datetime.strptime(payload["expires_at"], "%Y-%m-%d")
        now = datetime.utcnow()
        days_remaining = (expires_at - now).days
        if days_remaining < 0:
            return {
                "valid": False,
                "error": f"License expired on {payload['expires_at']} ({abs(days_remaining)} days ago)",
                "payload": payload,
                "days_remaining": 0,
            }
    except Exception:
        return {"valid": False, "error": "Invalid expiration date in license payload", "payload": payload, "days_remaining": 0}

    return {
        "valid": True,
        "error": None,
        "payload": payload,
        "days_remaining": days_remaining,
    }
