"""Create the daily schedule that starts ``morning-checkins`` every morning.

Run from the app root once the worker is deployed (so the workflow is registered):

    bash tools/uv.sh run --all-packages python scripts/create_schedule.py

The schedule runs as the deployment, at 08:00 Europe/Paris. Idempotent: it
reuses the schedule id ``morning-checkins-daily`` when it already exists.
"""

import asyncio

from mistralai import models
from mistralai_capabilities.workflows.client import get_client

SCHEDULE_ID = "morning-checkins-daily"
WORKFLOW = "morning-checkins"


async def main() -> None:
    client = await get_client()
    await client.workflows.schedules.schedule_workflow_async(
        workflow_identifier=WORKFLOW,
        schedule_id=SCHEDULE_ID,
        schedule=models.ScheduleDefinition(
            input={},
            cron="0 8 * * *",
            time_zone_name="Europe/Paris",
            overlap=models.ScheduleOverlap.SKIP,
        ),
    )
    print(f"Schedule {SCHEDULE_ID} set: {WORKFLOW} every day at 08:00 Europe/Paris")


if __name__ == "__main__":
    asyncio.run(main())
