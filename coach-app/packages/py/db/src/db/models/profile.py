"""A user's coaching profile: their goals and whether they finished onboarding."""

from datetime import UTC, datetime

from sqlalchemy import JSON, Column
from sqlmodel import Field, SQLModel


def _now() -> datetime:
    return datetime.now(UTC)


class Profile(SQLModel, table=True):
    __tablename__ = "profile"

    id: int | None = Field(default=None, primary_key=True)
    # Stable id of the signed-in user, from the gateway token's subject.
    user_id: str = Field(unique=True, index=True)
    goals: list[str] = Field(default_factory=list, sa_column=Column(JSON, nullable=False))
    onboarding_done: bool = False
    created_at: datetime = Field(default_factory=_now)
    updated_at: datetime = Field(default_factory=_now)
