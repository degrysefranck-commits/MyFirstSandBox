"""A daily check-in generated for a user: one question and one micro-action."""

from datetime import UTC, date, datetime

from sqlmodel import Field, SQLModel


def _now() -> datetime:
    return datetime.now(UTC)


class Checkin(SQLModel, table=True):
    __tablename__ = "checkin"

    id: int | None = Field(default=None, primary_key=True)
    user_id: str = Field(index=True)
    day: date = Field(index=True)
    question: str
    micro_action: str
    done: bool = False
    created_at: datetime = Field(default_factory=_now)
