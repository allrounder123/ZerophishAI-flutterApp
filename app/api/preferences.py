from fastapi import APIRouter, Depends
from pydantic import BaseModel
from sqlmodel import Session

from app.api.auth import get_current_user
from app.core.database import get_session
from app.models.user import User

router = APIRouter(prefix="/api/settings", tags=["settings"])


class NotificationPreferencesUpdate(BaseModel):
    security_alerts_enabled: bool
    weekly_report_enabled: bool


def _serialize_preferences(user: User) -> dict[str, bool]:
    return {
        "security_alerts_enabled": user.security_alerts_enabled,
        "weekly_report_enabled": user.weekly_report_enabled,
    }


@router.get("/notifications")
def get_notification_preferences(
    current_user: User = Depends(get_current_user),
) -> dict[str, bool]:
    return _serialize_preferences(current_user)


@router.put("/notifications")
def update_notification_preferences(
    payload: NotificationPreferencesUpdate,
    current_user: User = Depends(get_current_user),
    session: Session = Depends(get_session),
) -> dict[str, bool]:
    current_user.security_alerts_enabled = payload.security_alerts_enabled
    current_user.weekly_report_enabled = payload.weekly_report_enabled
    session.add(current_user)
    session.commit()
    session.refresh(current_user)
    return _serialize_preferences(current_user)
