from fastapi import APIRouter, Depends, HTTPException
from sqlmodel import Session

from app.api.auth import get_current_user
from app.core.database import get_session
from app.models.user import User
from app.services.subscriptions import (
    PLAN_CATALOG,
    get_monthly_scan_usage,
    get_plan,
)

router = APIRouter(prefix="/api", tags=["subscriptions"])


@router.get("/plans")
def list_plans():
    return {"plans": PLAN_CATALOG}


@router.get("/subscription")
def get_subscription(
    current_user: User = Depends(get_current_user),
    session: Session = Depends(get_session),
):
    plan = get_plan(current_user.subscription_plan)
    if plan is None:
        raise HTTPException(
            status_code=500,
            detail="The account has an unsupported subscription plan.",
        )

    scans_used, period_start, period_end = get_monthly_scan_usage(
        session,
        current_user.id,
    )
    return {
        "current_plan": plan,
        "scans_used": scans_used,
        "scan_limit": plan["scan_limit"],
        "scans_remaining": max(0, plan["scan_limit"] - scans_used),
        "period_start": period_start.isoformat(),
        "period_end": period_end.isoformat(),
    }
