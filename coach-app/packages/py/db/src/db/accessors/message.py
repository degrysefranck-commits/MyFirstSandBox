"""Reads and writes of the ``message`` table."""

from sqlmodel import col, select

from db.engine import get_session_maker
from db.models.message import Message


async def save_message(message: Message) -> Message:
    async with get_session_maker()() as session:
        message = await session.merge(message)
        await session.commit()
        await session.refresh(message)
    return message


async def list_messages(user_id: str, limit: int = 50) -> list[Message]:
    async with get_session_maker()() as session:
        rows = await session.execute(select(Message).where(Message.user_id == user_id).order_by(col(Message.id).desc()).limit(limit))
        return list(reversed(rows.scalars()))
