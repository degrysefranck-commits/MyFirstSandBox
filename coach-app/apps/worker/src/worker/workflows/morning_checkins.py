"""The ``morning-checkins`` workflow: fan today's check-in out to every onboarded user.

The schedule starts this workflow each morning; it starts one ``daily-checkin``
run per user.
"""

import mistralai.workflows as workflows
from mistralai.workflows import activity, workflow
from pydantic import BaseModel
from sqlmodel import select

with workflow.unsafe.imports_passed_through():
    from db.engine import get_session_maker
    from db.models.profile import Profile

    from worker.workflows.daily_checkin import CheckinRequest, CheckinResult, DailyCheckin


class MorningRequest(BaseModel):
    pass


class MorningResult(BaseModel):
    results: list[CheckinResult]


@activity
async def list_onboarded_user_ids() -> list[str]:
    """Every user who finished onboarding gets a check-in today."""
    async with get_session_maker()() as session:
        rows = await session.execute(select(Profile.user_id).where(Profile.onboarding_done.is_(True)))
        return list(rows.scalars())


@workflows.workflow.define(name="morning-checkins")
class MorningCheckins:
    @workflows.workflow.entrypoint
    async def run(self, request: MorningRequest) -> MorningResult:
        user_ids = await list_onboarded_user_ids()
        results = []
        for user_id in user_ids:
            result = await workflow.execute_workflow(DailyCheckin, CheckinRequest(user_id=user_id))
            results.append(result)
        return MorningResult(results=results)
