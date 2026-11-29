from datetime import datetime, timezone
from typing import Optional, Tuple

from sqlmodel import Session, func, select

from app.models.scan import ScanRecord

PLAN_CATALOG = (
    {
        "id": "Free",
        "name": "Free",
        "price_monthly": 0.0,
        "currency": "USD",
        "scan_limit": 100,
        "scan_types": ["URL", "Email"],
        "features": [
            "100 scans per month",
            "URL and email scanning",
            "Risk scores and scan results",
            "Dashboard and scan history",
        ],
    },
    {
        "id": "Pro",
        "name": "Pro",
        "price_monthly": 9.99,
        "currency": "USD",
        "scan_limit": 2000,
        "scan_types": ["URL", "Email", "Message"],
        "features": [
            "2,000 scans per month",
            "URL, email, and message scanning",
            "Detailed scan analysis",
            "Dashboard and scan history",
        ],
    },
    {
        "id": "Enterprise",
        "name": "Enterprise",
        "price_monthly": 49.99,
        "currency": "USD",
        "scan_limit": 10000,
        "scan_types": ["URL", "Email", "Message"],
        "features": [
            "10,000 scans per month",
            "URL, email, and message scanning",
            "Detailed scan analysis",
            "Dashboard and scan history",
        ],
    },
)


def get_plan(plan_id: str) -> Optional[dict]:
    return next((plan for plan in PLAN_CATALOG if plan["id"] == plan_id), None)


def current_billing_period(
    now: Optional[datetime] = None,
) -> Tuple[datetime, datetime]:
    current_time = now or datetime.now(timezone.utc)
    if current_time.tzinfo is None:
        current_time = current_time.replace(tzinfo=timezone.utc)
    else:
        current_time = current_time.astimezone(timezone.utc)

    start = current_time.replace(day=1, hour=0, minute=0, second=0, microsecond=0)
    if start.month == 12:
        end = start.replace(year=start.year + 1, month=1)
    else:
        end = start.replace(month=start.month + 1)
    return start, end


def get_monthly_scan_usage(
    session: Session,
    user_id: int,
    now: Optional[datetime] = None,
) -> Tuple[int, datetime, datetime]:
    period_start, period_end = current_billing_period(now)
    usage = session.exec(
        select(func.count(ScanRecord.id)).where(
            ScanRecord.user_id == user_id,
            ScanRecord.scanned_at >= period_start,
            ScanRecord.scanned_at < period_end,
        )
    ).one()
    return usage or 0, period_start, period_end
