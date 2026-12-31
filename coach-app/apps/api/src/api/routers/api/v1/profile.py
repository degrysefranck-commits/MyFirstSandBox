"""The caller's coaching profile: goals chosen at onboarding."""

from typing import Annotated

from db.accessors.profile import get_profile, save_profile
from db.models.profile import Profile
from fastapi import APIRouter, Depends
from pydantic import BaseModel, Field

from api.routers.api.v1 import require_caller

router = APIRouter(tags=["profile"])

CurrentUser = Annotated[str, Depends(require_caller)]


class ProfileUpdate(BaseModel):
    goals: list[str] = Field(min_length=1, max_length=3)
    onboarding_done: bool = True


class ProfileOut(BaseModel):
    user_id: str
    goals: list[str]
    onboarding_done: bool


@router.get("")
async def get_my_profile(user_id: CurrentUser) -> ProfileOut | None:
    """The caller's profile, or null before onboarding."""
    profile = await get_profile(user_id)
    if profile is None:
        return None
    return ProfileOut.model_validate(profile, from_attributes=True)


@router.put("")
async def put_my_profile(body: ProfileUpdate, user_id: CurrentUser) -> ProfileOut:
    """Create or update the caller's profile (onboarding)."""
    profile = await get_profile(user_id)
    if profile is None:
        profile = Profile(user_id=user_id)
    profile.goals = body.goals
    profile.onboarding_done = body.onboarding_done
    return ProfileOut.model_validate(await save_profile(profile), from_attributes=True)
