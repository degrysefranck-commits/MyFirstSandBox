"""The caller's daily check-ins."""

from datetime import UTC, date, datetime
from typing import Annotated

from db.accessors.checkin import count_done_checkins, get_checkin, get_checkin_by_id, list_recent_checkins, save_checkin
from fastapi import APIRouter, Depends, HTTPException, status
from mistralai_capabilities.workflows.client import start_workflow
from pydantic import BaseModel
from worker.workflows.daily_checkin import CheckinRequest, DailyCheckin

from api.routers.api.v1 import require_caller

router = APIRouter(tags=["checkins"])

CurrentUser = Annotated[str, Depends(require_caller)]


class CheckinOut(BaseModel):
    id: int
    day: date
    question: str
    micro_action: str
    done: bool
    created_at: datetime


class CheckinSummary(BaseModel):
    streak: int
    done_today: bool
    total_done: int


def _out(checkin) -> CheckinOut:
    return CheckinOut.model_validate(checkin, from_attributes=True)


@router.get("/today")
async def get_today_checkin(user_id: CurrentUser) -> CheckinOut | None:
    """The caller's check-in for today, if one was generated."""
    checkin = await get_checkin(user_id, date.today())
    return _out(checkin) if checkin else None


@router.get("")
async def list_my_checkins(user_id: CurrentUser, limit: int = 14) -> list[CheckinOut]:
    """The caller's most recent check-ins, newest first."""
    checkins = await list_recent_checkins(user_id, limit=limit)
    return [_out(c) for c in checkins]


@router.post("/generate", status_code=201)
async def generate_checkin(user_id: CurrentUser) -> CheckinOut:
    """Generate today's check-in on demand, right now."""
    run = await start_workflow(DailyCheckin, CheckinRequest(user_id=user_id), wait_for_result=True, timeout_seconds=90)
    checkin = await get_checkin(user_id, date.today())
    if checkin is None:
        raise HTTPException(status.HTTP_500_INTERNAL_SERVER_ERROR, "The check-in run finished but stored nothing")
    return _out(checkin)


@router.post("/{checkin_id}/done")
async def complete_checkin(checkin_id: int, user_id: CurrentUser) -> CheckinOut:
    """Mark one of the caller's check-ins done."""
    checkin = await get_checkin_by_id(checkin_id)
    if checkin is None or checkin.user_id != user_id:
        raise HTTPException(status.HTTP_404_NOT_FOUND, "No such check-in")
    checkin.done = True
    return _out(await save_checkin(checkin))


@router.get("/summary/stats")
async def get_stats(user_id: CurrentUser) -> CheckinSummary:
    """Streak (consecutive done days up to today), today's status, total done."""
    checkins = await list_recent_checkins(user_id, limit=60)
    by_day = {c.day: c.done for c in checkins}
    streak = 0
    day = date.today()
    if not by_day.get(day):
        day = day.fromordinal(day.toordinal() - 1)
    while by_day.get(day):
        streak += 1
        day = day.fromordinal(day.toordinal() - 1)
    return CheckinSummary(
        streak=streak,
        done_today=bool(by_day.get(date.today())),
        total_done=await count_done_checkins(user_id),
    )
