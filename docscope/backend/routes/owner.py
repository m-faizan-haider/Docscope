import re
import secrets
import string
from datetime import datetime
from fastapi import APIRouter, Depends, HTTPException, status, BackgroundTasks
from pydantic import BaseModel, EmailStr
from sqlalchemy.orm import Session
from sqlalchemy import func
from passlib.context import CryptContext

from database import get_db
from models import User, Department, Document, Query, Response, BlockedAttempt, AdminAlert, Company, UserRole
from models.models import RegistrationRequest, PLAN_LIMITS, VALID_PLAN_TIERS, VALID_INDUSTRIES
from schemas import (
    CompanyCreate, CompanyOut, OwnerOverview,
    UserOut, DepartmentOut, DocumentOut, AuditLogOut,
)
from auth.dependencies import require_owner
from services.chromadb_service import get_or_create_collection
from services.license_service import generate_license_key
from services.email_service import (
    send_registration_received,
    send_registration_approved_self_hosted,
    send_registration_approved_cloud,
    send_registration_approved_with_license,
    send_registration_rejected,
    send_new_registration_notification_to_owner,
)
from config import get_settings

router = APIRouter(prefix="/owner", tags=["Platform Owner"])
pwd_context = CryptContext(schemes=["bcrypt"], deprecated="auto")
settings = get_settings()


# ─── Pydantic schemas for registration ───────────────────────────────────────

class RegistrationRequestCreate(BaseModel):
    """Public form — no authentication required."""
    company_name:     str
    industry:         str
    admin_name:       str
    admin_email:      EmailStr
    employee_count:   str           # "1-10", "11-50", "51-200", "201-500", "500+"
    use_case:         str = ""
    deployment_model: str = "self_hosted"   # "self_hosted" | "cloud"
    plan_requested:   str = "trial"


class RegistrationRequestOut(BaseModel):
    request_id:       int
    company_name:     str
    industry:         str
    admin_name:       str
    admin_email:      str
    employee_count:   str
    use_case:         str | None
    deployment_model: str
    plan_requested:   str
    status:           str
    rejection_reason: str | None = None
    company_id:       int | None
    created_at:       datetime
    reviewed_at:      datetime | None

    class Config:
        from_attributes = True


class ApproveRequest(BaseModel):
    admin_username: str = ""    # leave empty to auto-generate
    initial_departments: list[str] = ["HR", "Finance", "Operations"]
    download_link: str = "https://drive.google.com/drive/folders/docscope-enterprise-package"
    days_valid: int = 365
    max_docs: int = 1000
    max_users: int = 50
    send_email: bool = True


class RejectRequest(BaseModel):
    reason: str = ""


# ─── Helper ───────────────────────────────────────────────────────────────────

def _generate_password(length: int = 12) -> str:
    """Generate a secure random password."""
    alphabet = string.ascii_letters + string.digits + "!@#$"
    return "".join(secrets.choice(alphabet) for _ in range(length))


def _make_collection_name(company_code: str, dept_name: str) -> str:
    safe_dept = re.sub(r"[^a-z0-9]+", "_", dept_name.lower()).strip("_") or "dept"
    return f"{company_code}_{safe_dept}_docs"[:63]


@router.get("/overview", response_model=OwnerOverview)
def get_owner_overview(
    owner: User = Depends(require_owner),
    db: Session = Depends(get_db),
):
    """Global system overview for the Platform Owner (Faizan)."""
    total_companies = db.query(Company).count()
    active_companies = db.query(Company).filter(Company.is_active == True).count()
    suspended_companies = total_companies - active_companies

    total_users = db.query(User).count()
    total_documents = db.query(Document).count()
    total_queries = db.query(Query).count()
    total_blocked = db.query(Query).filter(Query.was_blocked == True).count()
    total_alerts = db.query(AdminAlert).filter(AdminAlert.is_resolved == False).count()

    return OwnerOverview(
        total_companies=total_companies,
        active_companies=active_companies,
        suspended_companies=suspended_companies,
        total_users=total_users,
        total_documents=total_documents,
        total_queries=total_queries,
        total_blocked=total_blocked,
        total_alerts=total_alerts,
    )


@router.get("/companies", response_model=list[CompanyOut])
def list_all_companies(
    owner: User = Depends(require_owner),
    db: Session = Depends(get_db),
):
    """List all registered company tenants with statistics."""
    companies = db.query(Company).order_by(Company.created_at.desc()).all()
    results = []

    for c in companies:
        total_depts = db.query(Department).filter(Department.company_id == c.company_id).count()
        total_users = db.query(User).filter(User.company_id == c.company_id).count()
        # Count documents across departments in this company
        dept_ids = [d.dept_id for d in c.departments]
        total_docs = db.query(Document).filter(Document.dept_id.in_(dept_ids)).count() if dept_ids else 0

        results.append(CompanyOut(
            company_id=c.company_id,
            name=c.name,
            code=c.code,
            domain=c.domain,
            plan_tier=c.plan_tier,
            is_active=c.is_active,
            total_departments=total_depts,
            total_users=total_users,
            total_documents=total_docs,
            created_at=c.created_at,
        ))

    return results


@router.post("/companies", response_model=CompanyOut, status_code=201)
def create_company(
    data: CompanyCreate,
    owner: User = Depends(require_owner),
    db: Session = Depends(get_db),
):
    """
    Onboard a brand-new Company Tenant.
    1. Creates Company record.
    2. Initializes initial department vector collections in ChromaDB.
    3. Provisions the initial Company Admin account.
    """
    clean_code = data.code.strip().lower().replace(" ", "_")

    # Check for existing company name or code
    if db.query(Company).filter((Company.name == data.name) | (Company.code == clean_code)).first():
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=f"Company with name '{data.name}' or code '{clean_code}' already exists.",
        )

    # Check for existing admin username
    if db.query(User).filter(User.username == data.admin_username).first():
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=f"Username '{data.admin_username}' is already taken.",
        )

    # 1. Create Company
    company = Company(
        name=data.name.strip(),
        code=clean_code,
        domain=data.domain.strip() if data.domain else None,
        plan_tier=data.plan_tier,
        is_active=True,
    )
    db.add(company)
    db.commit()
    db.refresh(company)

    # 2. Create Initial Departments
    dept_names = data.initial_departments or ["Operations", "Finance", "HR"]
    created_depts = []
    first_dept_id = None

    for d_name in dept_names:
        clean_d = d_name.strip()
        safe_dept = re.sub(r"[^a-z0-9]+", "_", clean_d.lower()).strip("_") or "dept"
        coll_name = f"{clean_code}_{safe_dept}_docs"[:63]
        dept = Department(
            company_id=company.company_id,
            dept_name=clean_d,
            collection_name=coll_name,
        )
        db.add(dept)
        db.commit()
        db.refresh(dept)
        created_depts.append(dept)

        # Ensure collection is created in ChromaDB
        try:
            get_or_create_collection(coll_name)
        except Exception:
            pass

        if first_dept_id is None:
            first_dept_id = dept.dept_id

    # 3. Create Initial Company Administrator
    admin_user = User(
        company_id=company.company_id,
        dept_id=first_dept_id,
        username=data.admin_username.strip(),
        password_hash=pwd_context.hash(data.admin_password),
        role=UserRole.ADMIN,
        is_active=True,
    )
    db.add(admin_user)
    db.commit()

    return CompanyOut(
        company_id=company.company_id,
        name=company.name,
        code=company.code,
        domain=company.domain,
        plan_tier=company.plan_tier,
        is_active=company.is_active,
        total_departments=len(created_depts),
        total_users=1,
        total_documents=0,
        created_at=company.created_at,
    )


@router.patch("/companies/{company_id}/toggle-status")
def toggle_company_status(
    company_id: int,
    owner: User = Depends(require_owner),
    db: Session = Depends(get_db),
):
    """
    Master Kill-Switch for a company (e.g. unpaid invoice).
    Toggles is_active on the company. When deactivated, all company admins
    and employees are immediately barred from login and querying.
    """
    company = db.query(Company).filter(Company.company_id == company_id).first()
    if not company:
        raise HTTPException(status_code=404, detail="Company not found")

    company.is_active = not company.is_active
    db.commit()

    action_word = "activated" if company.is_active else "suspended"
    return {
        "company_id": company.company_id,
        "name": company.name,
        "is_active": company.is_active,
        "message": f"Company '{company.name}' has been {action_word}.",
    }


@router.get("/companies/{company_id}/details")
def get_company_details(
    company_id: int,
    owner: User = Depends(require_owner),
    db: Session = Depends(get_db),
):
    """Drill down into a specific company's departments, users, and documents."""
    company = db.query(Company).filter(Company.company_id == company_id).first()
    if not company:
        raise HTTPException(status_code=404, detail="Company not found")

    departments = db.query(Department).filter(Department.company_id == company_id).all()
    dept_ids = [d.dept_id for d in departments]

    users = db.query(User).filter(User.company_id == company_id).all()
    documents = db.query(Document).filter(Document.dept_id.in_(dept_ids)).all() if dept_ids else []

    return {
        "company": {
            "company_id": company.company_id,
            "name": company.name,
            "code": company.code,
            "domain": company.domain,
            "plan_tier": company.plan_tier,
            "is_active": company.is_active,
            "created_at": company.created_at.isoformat(),
        },
        "departments": [
            {
                "dept_id": d.dept_id,
                "dept_name": d.dept_name,
                "collection_name": d.collection_name,
                "document_count": db.query(Document).filter(Document.dept_id == d.dept_id).count(),
            }
            for d in departments
        ],
        "users": [
            {
                "user_id": u.user_id,
                "username": u.username,
                "role": u.role.value,
                "department_name": u.department.dept_name if u.department else "Unassigned",
                "is_active": u.is_active,
                "created_at": u.created_at.isoformat(),
            }
            for u in users
        ],
        "documents": [
            {
                "doc_id": doc.doc_id,
                "filename": doc.filename,
                "department_name": doc.department.dept_name if doc.department else "Unknown",
                "chunk_count": doc.chunk_count,
                "uploaded_at": doc.uploaded_at.isoformat(),
            }
            for doc in documents
        ],
    }


@router.get("/audit-logs", response_model=list[AuditLogOut])
def get_global_audit_logs(
    limit: int = 100,
    owner: User = Depends(require_owner),
    db: Session = Depends(get_db),
):
    """Platform-wide query audit logs across all company tenants."""
    queries = (
        db.query(Query)
        .order_by(Query.timestamp.desc())
        .limit(limit)
        .all()
    )

    results = []
    for q in queries:
        resp = db.query(Response).filter(Response.query_id == q.query_id).first()
        results.append(AuditLogOut(
            query_id=q.query_id,
            username=q.user.username if q.user else "Unknown",
            query_text=q.query_text,
            risk_score=q.risk_score,
            was_blocked=q.was_blocked,
            response_text=resp.response_text if resp else None,
            faithfulness_score=resp.faithfulness_score if resp else None,
            timestamp=q.timestamp,
        ))

    return results


@router.get("/alerts")
def get_global_alerts(
    owner: User = Depends(require_owner),
    db: Session = Depends(get_db),
):
    """Platform-wide security alerts across all companies."""
    from services.alert_service import get_active_alerts
    return get_active_alerts(db)



# ═══════════════════════════════════════════════════════════════════════════════
# PUBLIC REGISTRATION ENDPOINTS — no authentication required
# ═══════════════════════════════════════════════════════════════════════════════

@router.post("/register", status_code=201, tags=["Public Registration"])
def submit_registration_request(
    data: RegistrationRequestCreate,
    background_tasks: BackgroundTasks,
    db: Session = Depends(get_db),
):
    """
    PUBLIC endpoint — companies submit a registration request.
    No login required. Saves request as PENDING and notifies owner.

    Supports both deployment models:
      - self_hosted: owner sends Docker package manually
      - cloud:       owner provisions tenant via /owner/requests/{id}/approve
    """
    # Validate industry and plan
    if data.industry not in VALID_INDUSTRIES:
        raise HTTPException(400, detail=f"Invalid industry. Choose from: {', '.join(VALID_INDUSTRIES)}")
    if data.plan_requested not in VALID_PLAN_TIERS:
        raise HTTPException(400, detail=f"Invalid plan. Choose from: {', '.join(VALID_PLAN_TIERS)}")
    if data.deployment_model not in ("self_hosted", "cloud"):
        raise HTTPException(400, detail="deployment_model must be 'self_hosted' or 'cloud'")

    # Prevent duplicate pending requests from same email
    existing = db.query(RegistrationRequest).filter(
        RegistrationRequest.admin_email == str(data.admin_email),
        RegistrationRequest.status == "pending"
    ).first()
    if existing:
        raise HTTPException(409, detail="A pending registration request from this email already exists. Please wait for review.")

    # Save request
    req = RegistrationRequest(
        company_name     = data.company_name.strip(),
        industry         = data.industry,
        admin_name       = data.admin_name.strip(),
        admin_email      = str(data.admin_email).lower().strip(),
        employee_count   = data.employee_count,
        use_case         = data.use_case.strip() if data.use_case else None,
        deployment_model = data.deployment_model,
        plan_requested   = data.plan_requested,
        status           = "pending",
    )
    db.add(req)
    db.commit()
    db.refresh(req)

    # Send emails in background (non-blocking)
    background_tasks.add_task(
        send_registration_received,
        str(data.admin_email), data.admin_name, data.company_name
    )
    background_tasks.add_task(
        send_new_registration_notification_to_owner,
        data.company_name, data.industry, data.admin_name,
        str(data.admin_email), data.employee_count,
        data.deployment_model, data.plan_requested,
        data.use_case or "", req.request_id
    )

    return {
        "status": "submitted",
        "request_id": req.request_id,
        "message": f"Your registration request for '{data.company_name}' has been received. "
                   f"You will hear back at {data.admin_email} within 1-3 business days.",
    }


@router.get("/register/industries", tags=["Public Registration"])
def get_industries():
    """Return list of valid industries for registration form dropdown."""
    return {"industries": VALID_INDUSTRIES}


@router.get("/register/plans", tags=["Public Registration"])
def get_plans():
    """Return plan tiers and limits for registration form."""
    return {
        "plans": [
            {
                "tier": tier,
                "max_users":          limits["max_users"],
                "max_docs":           limits["max_docs"],
                "max_queries_month":  limits["max_queries_month"],
            }
            for tier, limits in PLAN_LIMITS.items()
        ]
    }


# ═══════════════════════════════════════════════════════════════════════════════
# OWNER-ONLY REGISTRATION MANAGEMENT ENDPOINTS
# ═══════════════════════════════════════════════════════════════════════════════

@router.get("/requests", response_model=list[RegistrationRequestOut], tags=["Owner — Requests"])
def list_registration_requests(
    status_filter: str = "all",   # "all" | "pending" | "approved" | "rejected"
    owner: User = Depends(require_owner),
    db: Session = Depends(get_db),
):
    """List all registration requests. Filter by status."""
    q = db.query(RegistrationRequest)
    if status_filter != "all":
        q = q.filter(RegistrationRequest.status == status_filter)
    return q.order_by(RegistrationRequest.created_at.desc()).all()


@router.get("/requests/{request_id}", response_model=RegistrationRequestOut, tags=["Owner — Requests"])
def get_registration_request(
    request_id: int,
    owner: User = Depends(require_owner),
    db: Session = Depends(get_db),
):
    """Get a single registration request by ID."""
    req = db.query(RegistrationRequest).filter(RegistrationRequest.request_id == request_id).first()
    if not req:
        raise HTTPException(404, detail="Registration request not found")
    return req


@router.post("/requests/{request_id}/approve", tags=["Owner — Requests"])
def approve_registration_request(
    request_id: int,
    data: ApproveRequest,
    background_tasks: BackgroundTasks,
    owner: User = Depends(require_owner),
    db: Session = Depends(get_db),
):
    """
    Approve a registration request.

    For BOTH deployment models:
      1. Creates the Company tenant in the database
      2. Creates initial departments + ChromaDB collections
      3. Creates the admin user with a secure password
      4. Sends welcome email with credentials

    For self_hosted: email explains how to run Docker on their own server.
    For cloud:       email gives direct login URL to the hosted app.
    """
    req = db.query(RegistrationRequest).filter(RegistrationRequest.request_id == request_id).first()
    if not req:
        raise HTTPException(404, detail="Registration request not found")
    if req.status != "pending":
        raise HTTPException(400, detail=f"Request is already '{req.status}', cannot approve again.")

    # Generate company code from name
    clean_code = re.sub(r"[^a-z0-9]+", "_", req.company_name.lower()).strip("_")[:20]

    # Avoid code collision
    existing_code = db.query(Company).filter(Company.code == clean_code).first()
    if existing_code:
        clean_code = f"{clean_code}_{request_id}"

    # Auto-generate admin username if not provided
    admin_username = data.admin_username.strip() if data.admin_username else \
        re.sub(r"[^a-z0-9]+", "", req.company_name.lower())[:10] + "_admin"

    # Ensure username is unique
    if db.query(User).filter(User.username == admin_username).first():
        admin_username = f"{admin_username}_{request_id}"

    # Generate a secure password
    admin_password = _generate_password(12)

    # 1. Create Company
    company = Company(
        name             = req.company_name,
        code             = clean_code,
        domain           = None,
        industry         = req.industry,
        plan_tier        = req.plan_requested,
        status           = "active",
        deployment_model = req.deployment_model,
        is_active        = True,
    )
    db.add(company)
    db.commit()
    db.refresh(company)

    # 2. Create Initial Departments + ChromaDB collections
    dept_names = data.initial_departments or ["HR", "Finance", "Operations"]
    created_depts = []
    first_dept_id = None

    for d_name in dept_names:
        coll_name = _make_collection_name(clean_code, d_name)
        dept = Department(
            company_id      = company.company_id,
            dept_name       = d_name.strip(),
            collection_name = coll_name,
        )
        db.add(dept)
        db.commit()
        db.refresh(dept)
        get_or_create_collection(coll_name)   # initialise ChromaDB collection
        created_depts.append(dept)
        if first_dept_id is None:
            first_dept_id = dept.dept_id

    # 3. Create Admin User
    admin_user = User(
        company_id    = company.company_id,
        dept_id       = first_dept_id,
        username      = admin_username,
        password_hash = pwd_context.hash(admin_password),
        role          = UserRole.ADMIN,
        is_active     = True,
    )
    db.add(admin_user)
    db.commit()

    # 4. Update request record
    req.status      = "approved"
    req.company_id  = company.company_id
    req.reviewed_at = datetime.utcnow()
    db.commit()

    # 5. Generate Cryptographic Offline License Key (HMAC-SHA256 Signed)
    license_key = generate_license_key(
        company_name=company.name,
        plan_tier=company.plan_tier or "enterprise",
        days_valid=data.days_valid or 365,
        max_docs=data.max_docs or 1000,
        max_users=data.max_users or 50,
    )

    # 6. Send comprehensive welcome & delivery email (background, non-blocking)
    login_url = f"{settings.app_base_url}"
    email_dispatched = False
    if data.send_email:
        background_tasks.add_task(
            send_registration_approved_with_license,
            admin_email=req.admin_email,
            admin_name=req.admin_name,
            company_name=company.name,
            admin_username=admin_username,
            admin_password=admin_password,
            license_key=license_key,
            download_link=data.download_link,
            plan_tier=company.plan_tier or "enterprise",
            days_valid=data.days_valid or 365,
            deployment_model=req.deployment_model,
            login_url=login_url,
        )
        email_dispatched = True

    return {
        "status": "approved",
        "company_id":     company.company_id,
        "company_name":   company.name,
        "admin_username": admin_username,
        "admin_password": admin_password,   # shown to owner once — not stored plain
        "license_key":    license_key,      # cryptographic license key for client
        "download_link":  data.download_link,
        "departments":    [d.dept_name for d in created_depts],
        "deployment_model": req.deployment_model,
        "email_sent_to":  req.admin_email,
        "email_dispatched": email_dispatched,
        "emails_enabled": settings.emails_enabled,
        "message": f"Company '{company.name}' provisioned successfully! "
                   f"Admin credentials: {admin_username} / {admin_password}. "
                   f"License key generated and attached.",
    }


@router.post("/requests/{request_id}/reject", tags=["Owner — Requests"])
def reject_registration_request(
    request_id: int,
    data: RejectRequest,
    background_tasks: BackgroundTasks,
    owner: User = Depends(require_owner),
    db: Session = Depends(get_db),
):
    """Reject a registration request with an optional reason."""
    req = db.query(RegistrationRequest).filter(RegistrationRequest.request_id == request_id).first()
    if not req:
        raise HTTPException(404, detail="Registration request not found")
    if req.status != "pending":
        raise HTTPException(400, detail=f"Request is already '{req.status}'.")

    req.status           = "rejected"
    req.rejection_reason = data.reason.strip() if data.reason else None
    req.reviewed_at      = datetime.utcnow()
    db.commit()

    background_tasks.add_task(
        send_registration_rejected,
        req.admin_email, req.admin_name, req.company_name, data.reason
    )

    return {
        "status":     "rejected",
        "request_id": request_id,
        "email_sent_to": req.admin_email,
        "message": f"Request #{request_id} rejected. "
                   f"{'Rejection email sent.' if settings.emails_enabled else 'Email disabled — notify manually.'}"
    }
