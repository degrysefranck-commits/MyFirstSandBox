"""Reads and writes of the ``routine`` table."""

from sqlmodel import col, select

from db.engine import get_session_maker
from db.models.routine import Routine


async def save_routine(routine: Routine) -> Routine:
    async with get_session_maker()() as session:
        routine = await session.merge(routine)
        await session.commit()
        await session.refresh(routine)
    return routine


async def list_routines(user_id: str, active_only: bool = True) -> list[Routine]:
    async with get_session_maker()() as session:
        statement = select(Routine).where(Routine.user_id == user_id)
        if active_only:
            statement = statement.where(Routine.active.is_(True))
        rows = await session.execute(statement.order_by(col(Routine.id)))
        return list(rows.scalars())
