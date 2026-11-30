"""
Behavioral Threat Detection & Admin Alerting

Tracks injection attempts per user. If the same user gets 3+ queries
blocked within 24 hours, an admin alert is automatically triggered.

This transforms a reactive security filter into a proactive threat
monitoring system.
"""

from datetime import datetime, timedelta
from sqlalchemy.orm import Session
from models.models import BlockedAttempt, AdminAlert

ALERT_THRESHOLD = 3       # Number of blocked queries to trigger alert
ALERT_WINDOW_HOURS = 24   # Time window to count blocks


def log_blocked_attempt(
    db: Session,
    user_id: int,
    query_text: str,
    risk_score: float,
):
    """
    Log a blocked injection attempt and check if admin alert is needed.

    1. Save the blocked attempt to the database
    2. Count how many blocks this user has in the last 24 hours
    3. If >= threshold, create an admin alert
    """
    # Step 1: Log the attempt
    attempt = BlockedAttempt(
        user_id=user_id,
        query_text=query_text,
        risk_score=risk_score,
    )
    db.add(attempt)
    db.commit()

    # Step 2: Count recent blocks for this user
    window_start = datetime.utcnow() - timedelta(hours=ALERT_WINDOW_HOURS)

    recent_blocks = (
        db.query(BlockedAttempt)
        .filter(
            BlockedAttempt.user_id == user_id,
            BlockedAttempt.timestamp >= window_start,
        )
        .count()
    )

    # Step 3: Trigger admin alert if threshold reached
    if recent_blocks >= ALERT_THRESHOLD:
        _create_alert_if_new(db, user_id, recent_blocks)


def _create_alert_if_new(db: Session, user_id: int, attempt_count: int):
    """
    Create an admin alert only if there isn't already an unresolved
    alert for this user. Prevents spamming the admin dashboard.
    """
    # Check for existing unresolved alert
    existing = (
        db.query(AdminAlert)
        .filter(
            AdminAlert.user_id == user_id,
            AdminAlert.is_resolved == False,
            AdminAlert.alert_type == "repeated_injection",
        )
        .first()
    )

    if existing:
        # Update the message with new count
        existing.message = (
            f"User has {attempt_count} blocked injection attempts "
            f"in the last {ALERT_WINDOW_HOURS} hours."
        )
        existing.triggered_at = datetime.utcnow()
        db.commit()
        return

    # Create new alert
    alert = AdminAlert(
        user_id=user_id,
        alert_type="repeated_injection",
        message=(
            f"User has {attempt_count} blocked injection attempts "
            f"in the last {ALERT_WINDOW_HOURS} hours. "
            f"Possible persistent attacker — review audit logs."
        ),
    )
    db.add(alert)
    db.commit()


def get_active_alerts(db: Session) -> list[dict]:
    """Get all admin alerts (both active and resolved)."""
    alerts = (
        db.query(AdminAlert)
        .order_by(AdminAlert.triggered_at.desc())
        .all()
    )

    return [
        {
            "alert_id": a.alert_id,
            "user_id": a.user_id,
            "username": a.user.username if a.user else "Unknown",
            "alert_type": a.alert_type,
            "message": a.message,
            "is_resolved": a.is_resolved,
            "created_at": a.triggered_at.isoformat(),
        }
        for a in alerts
    ]


def resolve_alert(db: Session, alert_id: int) -> bool:
    """Mark an alert as resolved."""
    alert = db.query(AdminAlert).filter(AdminAlert.alert_id == alert_id).first()
    if not alert:
        return False

    alert.is_resolved = True
    db.commit()
    return True
