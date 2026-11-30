from pydantic import BaseModel, Field
from datetime import datetime
from typing import Optional
from models.models import UserRole


# ─── Auth ───
class LoginRequest(BaseModel):
    username: str
    password: str


class RefreshRequest(BaseModel):
    refresh_token: str


class TokenResponse(BaseModel):
    access_token: str
    refresh_token: Optional[str] = None
    token_type: str = "bearer"
    role: str
    department: str
    company_id: Optional[int] = None
    company_name: Optional[str] = None


# ─── Companies (Multi-Tenant Platform Owner) ───
class CompanyCreate(BaseModel):
    name: str = Field(min_length=2, max_length=150)
    code: str = Field(min_length=2, max_length=50)
    domain: Optional[str] = None
    plan_tier: str = "Business"
    admin_username: str = Field(min_length=3, max_length=100)
    admin_password: str = Field(min_length=6)
    initial_departments: list[str] = ["HR", "Finance", "Operations"]


class CompanyOut(BaseModel):
    company_id: int
    name: str
    code: str
    domain: Optional[str] = None
    plan_tier: str
    is_active: bool
    total_departments: int = 0
    total_users: int = 0
    total_documents: int = 0
    created_at: datetime

    class Config:
        from_attributes = True


class OwnerOverview(BaseModel):
    total_companies: int
    active_companies: int
    suspended_companies: int
    total_users: int
    total_documents: int
    total_queries: int
    total_blocked: int
    total_alerts: int


# ─── Users ───
class UserCreate(BaseModel):
    username: str = Field(min_length=3, max_length=100)
    password: str = Field(min_length=6)
    dept_id: int
    role: UserRole = UserRole.EMPLOYEE


class UserOut(BaseModel):
    user_id: int
    username: str
    role: UserRole
    dept_id: Optional[int] = None
    department_name: Optional[str] = None
    company_id: Optional[int] = None
    company_name: Optional[str] = None
    is_active: bool
    created_at: datetime

    class Config:
        from_attributes = True


# ─── Departments ───
class DepartmentCreate(BaseModel):
    dept_name: str = Field(min_length=2, max_length=100)


class DepartmentOut(BaseModel):
    dept_id: int
    dept_name: str
    collection_name: str
    company_id: Optional[int] = None
    company_name: Optional[str] = None
    document_count: int = 0
    created_at: datetime

    class Config:
        from_attributes = True


# ─── Documents ───
class DocumentOut(BaseModel):
    doc_id: int
    filename: str
    dept_id: int
    department_name: str
    chunk_count: int
    uploaded_by: int
    uploaded_at: datetime
    status: str = "ready"          # processing | ready | failed
    error_message: str | None = None

    class Config:
        from_attributes = True


class UploadAccepted(BaseModel):
    """Returned immediately when async upload is accepted."""
    doc_id: int
    filename: str
    dept_id: int
    status: str            # always "processing" on upload
    message: str


class UploadError(BaseModel):
    filename: str
    error: str


class MultiUploadResponse(BaseModel):
    success_count: int
    failed_count: int
    documents: list[DocumentOut]
    errors: list[UploadError]


# ─── Query (Module 2 — placeholder) ───
class QueryRequest(BaseModel):
    query_text: str = Field(min_length=3)


class QueryResponse(BaseModel):
    answer: str
    risk_score: float
    faithfulness_score: float
    source_chunks: list[str] = []
    was_blocked: bool = False


# ─── Admin Dashboard ───
class AuditLogOut(BaseModel):
    query_id: int
    username: str
    query_text: str
    risk_score: float
    was_blocked: bool
    response_text: Optional[str] = None
    faithfulness_score: Optional[float] = None
    timestamp: datetime

    class Config:
        from_attributes = True


class DashboardStats(BaseModel):
    company_name: Optional[str] = None
    total_users: int
    total_documents: int
    total_queries: int
    blocked_queries: int
    flagged_responses: int
    active_alerts: int
