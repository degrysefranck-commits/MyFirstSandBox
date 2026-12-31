"""Reads and writes of the ``checkin`` table."""

from datetime import date

from sqlmodel import col, select

from db.engine import get_session_maker
from db.models.checkin import Checkin


async def save_checkin(checkin: Checkin) -> Checkin:
    async with get_session_maker()() as session:
        checkin = await session.merge(checkin)
        await session.commit()
        await session.refresh(checkin)
    return checkin


async def get_checkin(user_id: str, day: date) -> Checkin | None:
    async with get_session_maker()() as session:
        rows = await session.execute(select(Checkin).where(Checkin.user_id == user_id, Checkin.day == day))
        return rows.scalar_one_or_none()


async def get_checkin_by_id(checkin_id: int) -> Checkin | None:
    async with get_session_maker()() as session:
        return await session.get(Checkin, checkin_id)


async def list_recent_checkins(user_id: str, limit: int = 7) -> list[Checkin]:
    async with get_session_maker()() as session:
        rows = await session.execute(select(Checkin).where(Checkin.user_id == user_id).order_by(col(Checkin.day).desc()).limit(limit))
        return list(rows.scalars())


async def count_done_checkins(user_id: str) -> int:
    async with get_session_maker()() as session:
        rows = await session.execute(select(Checkin).where(Checkin.user_id == user_id, Checkin.done.is_(True)))
        return len(list(rows.scalars()))
