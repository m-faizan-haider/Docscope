import enum
from datetime import datetime
from sqlalchemy import (
    Column, Integer, String, Float, Boolean, Text,
    DateTime, ForeignKey, Enum, UniqueConstraint
)
from sqlalchemy.orm import relationship
from database import Base


# ─── Plan tier definitions (used by middleware + UI) ───────────────────────────
# None = unlimited.  These are enforced in main.py plan_limit_check middleware.
PLAN_LIMITS = {
    "trial":        {"max_users": 3,   "max_docs": 10,  "max_queries_month": 100},
    "starter":      {"max_users": 10,  "max_docs": 50,  "max_queries_month": 1000},
    "professional": {"max_users": 50,  "max_docs": None, "max_queries_month": 5000},
    "enterprise":   {"max_users": None, "max_docs": None, "max_queries_month": None},
}

VALID_PLAN_TIERS = list(PLAN_LIMITS.keys())

VALID_INDUSTRIES = [
    "Technology", "Healthcare", "Finance & Banking", "Legal",
    "Education", "Manufacturing", "Retail", "Government",
    "Real Estate", "Consulting", "Media & Entertainment", "Other"
]


class UserRole(str, enum.Enum):
    OWNER = "owner"
    ADMIN = "admin"
    EMPLOYEE = "employee"


class RegistrationRequest(Base):
    """
    Tracks self-service company registration requests submitted via public form.
    Status lifecycle: pending → approved | rejected

    Designed to support both:
      - Model A (self-hosted): approved companies get a Docker package + setup guide
      - Model B (cloud-hosted): approved companies get a live tenant provisioned automatically
    The `deployment_model` column records which model was requested.
    """
    __tablename__ = "registration_requests"

    request_id      = Column(Integer, primary_key=True, autoincrement=True)
    company_name    = Column(String(150), nullable=False)
    industry        = Column(String(100), nullable=False)
    admin_name      = Column(String(150), nullable=False)
    admin_email     = Column(String(255), nullable=False, index=True)
    employee_count  = Column(String(50), nullable=False)   # "1-10", "11-50", etc.
    use_case        = Column(Text, nullable=True)           # Why do you need DocScope?
    deployment_model = Column(String(20), default="self_hosted")  # "self_hosted" | "cloud"
    plan_requested  = Column(String(50), default="trial")  # trial | starter | professional | enterprise
    status          = Column(String(20), default="pending", index=True)  # pending | approved | rejected
    rejection_reason = Column(Text, nullable=True)
    # Set when approved — links to the provisioned company tenant
    company_id      = Column(Integer, ForeignKey("companies.company_id"), nullable=True)
    reviewed_at     = Column(DateTime, nullable=True)
    created_at      = Column(DateTime, default=datetime.utcnow)

    # Relationships
    company = relationship("Company", foreign_keys=[company_id])


class Company(Base):
    __tablename__ = "companies"

    company_id = Column(Integer, primary_key=True, autoincrement=True)
    name       = Column(String(150), unique=True, nullable=False)
    code       = Column(String(50), unique=True, nullable=False, index=True)
    domain     = Column(String(100), nullable=True)
    industry   = Column(String(100), nullable=True)             # NEW: industry tag
    plan_tier  = Column(String(50), default="trial")            # trial | starter | professional | enterprise
    status     = Column(String(20), default="active", index=True) # NEW: active | suspended | pending
    deployment_model = Column(String(20), default="self_hosted")  # NEW: "self_hosted" | "cloud"
    is_active  = Column(Boolean, default=True)                  # Master subscription toggle
    created_at = Column(DateTime, default=datetime.utcnow)

    # Relationships
    departments = relationship("Department", back_populates="company", cascade="all, delete-orphan")
    users       = relationship("User", back_populates="company")


class User(Base):
    __tablename__ = "users"

    user_id = Column(Integer, primary_key=True, autoincrement=True)
    company_id = Column(Integer, ForeignKey("companies.company_id"), nullable=True)
    dept_id = Column(Integer, ForeignKey("departments.dept_id"), nullable=True)
    username = Column(String(100), unique=True, nullable=False, index=True)
    password_hash = Column(String(255), nullable=False)
    role = Column(Enum(UserRole), nullable=False, default=UserRole.EMPLOYEE)
    is_active = Column(Boolean, default=True)
    created_at = Column(DateTime, default=datetime.utcnow)

    # Relationships
    company = relationship("Company", back_populates="users")
    department = relationship("Department", back_populates="users")
    queries = relationship("Query", back_populates="user")
    blocked_attempts = relationship("BlockedAttempt", back_populates="user")
    admin_alerts = relationship("AdminAlert", back_populates="user")


class Department(Base):
    __tablename__ = "departments"
    __table_args__ = (UniqueConstraint('company_id', 'dept_name', name='uq_company_dept_name'),)

    dept_id = Column(Integer, primary_key=True, autoincrement=True)
    company_id = Column(Integer, ForeignKey("companies.company_id"), nullable=True)
    dept_name = Column(String(100), nullable=False)
    collection_name = Column(String(100), unique=True, nullable=False)
    created_at = Column(DateTime, default=datetime.utcnow)

    # Relationships
    company = relationship("Company", back_populates="departments")
    users = relationship("User", back_populates="department")
    documents = relationship("Document", back_populates="department")


class Document(Base):
    __tablename__ = "documents"

    doc_id = Column(Integer, primary_key=True, autoincrement=True)
    dept_id = Column(Integer, ForeignKey("departments.dept_id"), nullable=False)
    filename = Column(String(255), nullable=False)
    file_path = Column(String(500), nullable=True)
    uploaded_by = Column(Integer, ForeignKey("users.user_id"), nullable=False)
    chunk_count = Column(Integer, default=0)
    uploaded_at = Column(DateTime, default=datetime.utcnow)
    # Async processing status: processing | ready | failed
    status = Column(String(20), default="processing", index=True)
    error_message = Column(Text, nullable=True)

    # Relationships
    department = relationship("Department", back_populates="documents")
    uploader = relationship("User")


class Query(Base):
    __tablename__ = "queries"

    query_id = Column(Integer, primary_key=True, autoincrement=True)
    user_id = Column(Integer, ForeignKey("users.user_id"), nullable=False)
    query_text = Column(Text, nullable=False)
    risk_score = Column(Float, default=0.0)
    was_blocked = Column(Boolean, default=False)
    timestamp = Column(DateTime, default=datetime.utcnow)

    # Relationships
    user = relationship("User", back_populates="queries")
    response = relationship("Response", back_populates="query", uselist=False)


class Response(Base):
    __tablename__ = "responses"

    response_id = Column(Integer, primary_key=True, autoincrement=True)
    query_id = Column(Integer, ForeignKey("queries.query_id"), nullable=False)
    response_text = Column(Text, nullable=False)
    faithfulness_score = Column(Float, default=0.0)
    is_flagged = Column(Boolean, default=False)
    created_at = Column(DateTime, default=datetime.utcnow)

    # Relationships
    query = relationship("Query", back_populates="response")


class BlockedAttempt(Base):
    __tablename__ = "blocked_attempts"

    attempt_id = Column(Integer, primary_key=True, autoincrement=True)
    user_id = Column(Integer, ForeignKey("users.user_id"), nullable=False)
    query_text = Column(Text, nullable=False)
    risk_score = Column(Float, nullable=False)
    timestamp = Column(DateTime, default=datetime.utcnow)

    # Relationships
    user = relationship("User", back_populates="blocked_attempts")


class AdminAlert(Base):
    __tablename__ = "admin_alerts"

    alert_id = Column(Integer, primary_key=True, autoincrement=True)
    user_id = Column(Integer, ForeignKey("users.user_id"), nullable=False)
    alert_type = Column(String(50), nullable=False)  # e.g., "repeated_injection"
    message = Column(Text, nullable=True)
    is_resolved = Column(Boolean, default=False)
    triggered_at = Column(DateTime, default=datetime.utcnow)

    # Relationships
    user = relationship("User", back_populates="admin_alerts")


class ChatSession(Base):
    __tablename__ = "chat_sessions"

    session_id = Column(Integer, primary_key=True, autoincrement=True)
    user_id = Column(Integer, ForeignKey("users.user_id"), nullable=False)
    title = Column(String(255), nullable=False, default="New Conversation")
    created_at = Column(DateTime, default=datetime.utcnow)
    updated_at = Column(DateTime, default=datetime.utcnow, onupdate=datetime.utcnow)

    # Relationships
    user = relationship("User")
    messages = relationship("ChatMessage", back_populates="session", cascade="all, delete-orphan", order_by="ChatMessage.created_at")


class ChatMessage(Base):
    __tablename__ = "chat_messages"

    message_id = Column(Integer, primary_key=True, autoincrement=True)
    session_id = Column(Integer, ForeignKey("chat_sessions.session_id"), nullable=False)
    role = Column(String(20), nullable=False)  # "user" or "assistant"
    content = Column(Text, nullable=False)
    risk_score = Column(Float, nullable=True)
    faithfulness_score = Column(Float, nullable=True)
    source_chunks = Column(Text, nullable=True)  # JSON-encoded list of chunks
    created_at = Column(DateTime, default=datetime.utcnow)

    # Relationships
    session = relationship("ChatSession", back_populates="messages")
