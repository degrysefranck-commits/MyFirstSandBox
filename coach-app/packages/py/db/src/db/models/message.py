"""One message of a user's conversation with their coach."""

from datetime import UTC, datetime

from sqlmodel import Field, SQLModel


def _now() -> datetime:
    return datetime.now(UTC)


class Message(SQLModel, table=True):
    __tablename__ = "message"

    id: int | None = Field(default=None, primary_key=True)
    user_id: str = Field(index=True)
    # "user" or "assistant"; validated by the API's pydantic models.
    role: str
    content: str
    created_at: datetime = Field(default_factory=_now)
