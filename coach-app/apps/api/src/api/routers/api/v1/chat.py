"""The caller's conversation with their coach."""

from datetime import datetime
from typing import Annotated, Literal

from db.accessors.message import list_messages, save_message
from db.models.message import Message
from env.coaching import env as coaching_env
from fastapi import APIRouter, Depends
from mistralai.client.models import AssistantMessage, SystemMessage, UserMessage
from pydantic import BaseModel
from utils.mistral import caller_mistral_client
from worker.coaching import COACH_SYSTEM_PROMPT

from api.routers.api.v1 import require_caller

router = APIRouter(tags=["chat"])

CurrentUser = Annotated[str, Depends(require_caller)]

HISTORY_LIMIT = 30


class ChatMessage(BaseModel):
    role: Literal["user", "assistant"]
    content: str
    created_at: datetime


class NewMessage(BaseModel):
    content: str


class ChatReply(BaseModel):
    reply: str
    history: list[ChatMessage]


@router.get("")
async def get_history(user_id: CurrentUser) -> list[ChatMessage]:
    """The caller's conversation, oldest first."""
    messages = await list_messages(user_id, limit=HISTORY_LIMIT)
    return [ChatMessage.model_validate(m, from_attributes=True) for m in messages]


@router.post("", status_code=201)
async def post_message(body: NewMessage, user_id: CurrentUser) -> ChatReply:
    """Send a message to the coach and get its reply."""
    await save_message(Message(user_id=user_id, role="user", content=body.content))
    history = await list_messages(user_id, limit=HISTORY_LIMIT)
    request_messages = [SystemMessage(content=COACH_SYSTEM_PROMPT)] + [
        UserMessage(content=m.content) if m.role == "user" else AssistantMessage(content=m.content) for m in history
    ]
    response = await caller_mistral_client().chat.complete_async(
        model=coaching_env.coach_model,
        messages=request_messages,
    )
    reply = response.choices[0].message.content or ""
    await save_message(Message(user_id=user_id, role="assistant", content=reply))
    return ChatReply(reply=reply, history=[ChatMessage.model_validate(m, from_attributes=True) for m in await list_messages(user_id, limit=HISTORY_LIMIT)])
