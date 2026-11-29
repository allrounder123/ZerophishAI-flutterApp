# from typing import Optional
# from sqlmodel import Field, SQLModel
# from datetime import datetime

# class UserBase(SQLModel):
#     email: str = Field(unique=True, index=True)
#     full_name: Optional[str] = None
#     is_active: bool = True
#     is_superuser: bool = False

# class User(UserBase, table=True):
#     id: Optional[int] = Field(default=None, primary_key=True)
#     hashed_password: str
#     created_at: datetime = Field(default_factory=datetime.utcnow)

# class UserCreate(UserBase):
#     password: str

# class UserRead(UserBase):
#     id: int
#     created_at: datetime

from typing import Optional
from datetime import datetime, timezone

from sqlmodel import Field, SQLModel


class UserBase(SQLModel):
    email: str = Field(unique=True, index=True)
    full_name: Optional[str] = None
    is_active: bool = True
    is_superuser: bool = False


class User(UserBase, table=True):
    id: Optional[int] = Field(default=None, primary_key=True)
    hashed_password: str
    subscription_plan: str = Field(default="Free")
    security_alerts_enabled: bool = Field(default=True)
    weekly_report_enabled: bool = Field(default=False)
    created_at: datetime = Field(
        default_factory=lambda: datetime.now(timezone.utc)
    )


class UserCreate(UserBase):
    password: str


class UserRead(UserBase):
    id: int
    created_at: datetime
