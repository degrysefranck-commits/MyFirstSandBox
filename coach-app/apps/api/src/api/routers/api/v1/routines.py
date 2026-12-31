"""The caller's routines."""

from datetime import UTC, datetime
from typing import Annotated

from db.accessors.routine import list_routines, save_routine
from db.models.routine import Routine
from fastapi import APIRouter, Depends
from pydantic import BaseModel

from api.routers.api.v1 import require_caller

router = APIRouter(tags=["routines"])

CurrentUser = Annotated[str, Depends(require_caller)]


class NewRoutine(BaseModel):
    title: str
    detail: str = ""


class RoutineOut(BaseModel):
    id: int
    title: str
    detail: str
    active: bool
    created_at: datetime


@router.get("")
async def list_my_routines(user_id: CurrentUser) -> list[RoutineOut]:
    """The caller's active routines."""
    routines = await list_routines(user_id)
    return [RoutineOut.model_validate(r, from_attributes=True) for r in routines]


@router.post("", status_code=201)
async def create_routine(body: NewRoutine, user_id: CurrentUser) -> RoutineOut:
    """Add a routine to the caller's plan."""
    routine = await save_routine(Routine(user_id=user_id, title=body.title, detail=body.detail, created_at=datetime.now(UTC)))
    return RoutineOut.model_validate(routine, from_attributes=True)
