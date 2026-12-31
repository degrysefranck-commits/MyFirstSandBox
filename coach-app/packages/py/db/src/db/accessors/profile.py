"""Reads and writes of the ``profile`` table."""

from datetime import UTC, datetime

from sqlmodel import select

from db.engine import get_session_maker
from db.models.profile import Profile


async def get_profile(user_id: str) -> Profile | None:
    async with get_session_maker()() as session:
        rows = await session.execute(select(Profile).where(Profile.user_id == user_id))
        return rows.scalar_one_or_none()


async def save_profile(profile: Profile) -> Profile:
    """Insert a new profile, or write the changes to one read earlier."""
    profile.updated_at = datetime.now(UTC)
    async with get_session_maker()() as session:
        profile = await session.merge(profile)
        await session.commit()
        await session.refresh(profile)
    return profile
