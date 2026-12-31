"""Create the coaching tables: profile, routine, checkin, message.

Revision ID: coaching_0001
Revises:
Create Date: 2026-01-01

"""

from collections.abc import Sequence

import sqlalchemy as sa
from alembic import op

revision: str = "coaching_0001"
down_revision: str | Sequence[str] | None = None
branch_labels: str | Sequence[str] | None = ("coaching",)
depends_on: str | Sequence[str] | None = None


def upgrade() -> None:
    op.create_table(
        "profile",
        sa.Column("id", sa.Integer(), primary_key=True),
        sa.Column("user_id", sa.String(), nullable=False, unique=True),
        sa.Column("goals", sa.JSON(), nullable=False),
        sa.Column("onboarding_done", sa.Boolean(), nullable=False),
        sa.Column("created_at", sa.DateTime(timezone=True), nullable=False),
        sa.Column("updated_at", sa.DateTime(timezone=True), nullable=False),
    )
    op.create_index("ix_profile_user_id", "profile", ["user_id"], unique=True)
    op.create_table(
        "routine",
        sa.Column("id", sa.Integer(), primary_key=True),
        sa.Column("user_id", sa.String(), nullable=False),
        sa.Column("title", sa.String(), nullable=False),
        sa.Column("detail", sa.String(), nullable=False),
        sa.Column("active", sa.Boolean(), nullable=False),
        sa.Column("created_at", sa.DateTime(timezone=True), nullable=False),
    )
    op.create_index("ix_routine_user_id", "routine", ["user_id"])
    op.create_table(
        "checkin",
        sa.Column("id", sa.Integer(), primary_key=True),
        sa.Column("user_id", sa.String(), nullable=False),
        sa.Column("day", sa.Date(), nullable=False),
        sa.Column("question", sa.String(), nullable=False),
        sa.Column("micro_action", sa.String(), nullable=False),
        sa.Column("done", sa.Boolean(), nullable=False),
        sa.Column("created_at", sa.DateTime(timezone=True), nullable=False),
    )
    op.create_index("ix_checkin_user_id", "checkin", ["user_id"])
    op.create_index("ix_checkin_day", "checkin", ["day"])
    op.create_table(
        "message",
        sa.Column("id", sa.Integer(), primary_key=True),
        sa.Column("user_id", sa.String(), nullable=False),
        sa.Column("role", sa.String(), nullable=False),
        sa.Column("content", sa.String(), nullable=False),
        sa.Column("created_at", sa.DateTime(timezone=True), nullable=False),
    )
    op.create_index("ix_message_user_id", "message", ["user_id"])


def downgrade() -> None:
    op.drop_index("ix_message_user_id", table_name="message")
    op.drop_table("message")
    op.drop_index("ix_checkin_day", table_name="checkin")
    op.drop_index("ix_checkin_user_id", table_name="checkin")
    op.drop_table("checkin")
    op.drop_index("ix_routine_user_id", table_name="routine")
    op.drop_table("routine")
    op.drop_index("ix_profile_user_id", table_name="profile")
    op.drop_table("profile")
