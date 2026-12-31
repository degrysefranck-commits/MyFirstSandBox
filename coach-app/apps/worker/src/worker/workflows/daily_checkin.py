"""The ``daily-checkin`` workflow: generate and store one user's check-in for a day."""

import json

import mistralai.workflows as workflows
from mistralai.workflows import activity, workflow
from pydantic import BaseModel

with workflow.unsafe.imports_passed_through():
    from datetime import date

    from db.accessors.checkin import get_checkin, list_recent_checkins, save_checkin
    from db.accessors.message import list_messages
    from db.accessors.profile import get_profile
    from db.accessors.routine import list_routines
    from db.models.checkin import Checkin
    from env.coaching import env
    from mistralai.client.models import ChatCompletionRequest, SystemMessage, UserMessage
    from mistralai.workflows.plugins.mistralai import chat_parse_to_model

    from worker.coaching import CHECKIN_SYSTEM_PROMPT, CheckinPlan


class CheckinRequest(BaseModel):
    user_id: str


class CheckinResult(BaseModel):
    user_id: str
    day: str
    question: str
    micro_action: str
    already_existed: bool


@activity
async def load_user_context(user_id: str) -> dict:
    """Read the user's profile, routines, recent check-ins and messages."""
    profile = await get_profile(user_id)
    routines = await list_routines(user_id)
    checkins = await list_recent_checkins(user_id, limit=7)
    messages = await list_messages(user_id, limit=10)
    return {
        "goals": profile.goals if profile else [],
        "onboarding_done": profile.onboarding_done if profile else False,
        "routines": [{"title": r.title, "detail": r.detail} for r in routines],
        "recent_checkins": [
            {"day": c.day.isoformat(), "micro_action": c.micro_action, "done": c.done} for c in checkins
        ],
        "recent_messages": [{"role": m.role, "content": m.content} for m in messages],
    }


@activity
async def generate_checkin(context: dict) -> CheckinPlan:
    """Ask the coach model for today's question and micro-action."""
    request = ChatCompletionRequest(
        model=env.coach_model,
        messages=[
            SystemMessage(content=CHECKIN_SYSTEM_PROMPT),
            UserMessage(content=f"User context:\n{json.dumps(context, indent=2, ensure_ascii=False)}"),
        ],
    )
    return await chat_parse_to_model(CheckinPlan, request)


@activity
async def store_checkin(user_id: str, day: str, plan: CheckinPlan) -> bool:
    """Store the check-in; return False when one already exists for that day."""
    existing = await get_checkin(user_id, date.fromisoformat(day))
    if existing is not None:
        return False
    await save_checkin(Checkin(user_id=user_id, day=date.fromisoformat(day), question=plan.question, micro_action=plan.micro_action))
    return True


@workflows.workflow.define(name="daily-checkin", search_keys=["user_id"])
class DailyCheckin:
    @workflows.workflow.entrypoint
    async def run(self, request: CheckinRequest) -> CheckinResult:
        day = workflow.now().date().isoformat()
        context = await load_user_context(request.user_id)
        plan = await generate_checkin(context)
        stored = await store_checkin(request.user_id, day, plan)
        return CheckinResult(
            user_id=request.user_id,
            day=day,
            question=plan.question,
            micro_action=plan.micro_action,
            already_existed=not stored,
        )
