from fastapi import APIRouter, Depends, HTTPException, status
from pydantic import BaseModel, Field
from sqlalchemy.orm import Session
from passlib.context import CryptContext
from database import get_db
from models import User
from schemas import LoginRequest, RefreshRequest, TokenResponse
from auth.dependencies import get_current_user
from auth.jwt_handler import (
    create_access_token,
    create_refresh_token,
    verify_refresh_token,
)

router = APIRouter(prefix="/auth", tags=["Authentication"])

pwd_context = CryptContext(schemes=["bcrypt"], deprecated="auto")


@router.post("/login", response_model=TokenResponse)
def login(request: LoginRequest, db: Session = Depends(get_db)):
    """Authenticate user and return JWT access and refresh tokens with role + department."""
    user = db.query(User).filter(User.username == request.username).first()

    if not user or not pwd_context.verify(request.password, user.password_hash):
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Invalid username or password",
        )

    if not user.is_active:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Account is deactivated",
        )

    # If user belongs to a company, ensure the company is active (not suspended for billing)
    if user.company and not user.company.is_active:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail=f"Subscription for '{user.company.name}' is currently suspended. Please contact platform support.",
        )

    dept_coll = user.department.collection_name if user.department else "general"
    dept_name = user.department.dept_name if user.department else "General"
    comp_id = user.company_id
    comp_name = user.company.name if user.company else ("DocScope Platform" if user.role.value == "owner" else "Unassigned")

    access_token = create_access_token({
        "user_id": user.user_id,
        "department": dept_coll,
        "dept_name": dept_name,
        "role": user.role.value,
        "company_id": comp_id,
        "company_name": comp_name,
    })
    refresh_token = create_refresh_token({
        "user_id": user.user_id,
    })

    return TokenResponse(
        access_token=access_token,
        refresh_token=refresh_token,
        role=user.role.value,
        department=dept_name,
        company_id=comp_id,
        company_name=comp_name,
    )


@router.post("/refresh", response_model=TokenResponse)
def refresh_token(request: RefreshRequest, db: Session = Depends(get_db)):
    """Exchange a valid refresh token for a new access token and refreshed refresh token."""
    payload = verify_refresh_token(request.refresh_token)
    if not payload or "user_id" not in payload:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Invalid or expired refresh token",
        )

    user = db.query(User).filter(User.user_id == payload["user_id"]).first()
    if not user or not user.is_active:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="User not found or deactivated",
        )

    if user.company and not user.company.is_active:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail=f"Subscription for '{user.company.name}' is currently suspended.",
        )

    dept_coll = user.department.collection_name if user.department else "general"
    dept_name = user.department.dept_name if user.department else "General"
    comp_id = user.company_id
    comp_name = user.company.name if user.company else ("DocScope Platform" if user.role.value == "owner" else "Unassigned")

    new_access_token = create_access_token({
        "user_id": user.user_id,
        "department": dept_coll,
        "dept_name": dept_name,
        "role": user.role.value,
        "company_id": comp_id,
        "company_name": comp_name,
    })
    new_refresh_token = create_refresh_token({
        "user_id": user.user_id,
    })

    return TokenResponse(
        access_token=new_access_token,
        refresh_token=new_refresh_token,
        role=user.role.value,
        department=dept_name,
        company_id=comp_id,
        company_name=comp_name,
    )


class ChangePasswordRequest(BaseModel):
    old_password: str = Field(..., min_length=1)
    new_password: str = Field(..., min_length=8, max_length=128)


@router.post("/change-password")
def change_password(
    request: ChangePasswordRequest,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """Allow any authenticated user to optionally replace their own password."""
    if not pwd_context.verify(request.old_password, current_user.password_hash):
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Current password is incorrect",
        )
    if request.old_password == request.new_password:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="New password must be different from current password",
        )
    current_user.password_hash = pwd_context.hash(request.new_password)
    db.commit()
    return {"message": "Password changed successfully"}
