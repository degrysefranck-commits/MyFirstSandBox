"""Tests for the gateway-token user id, which scopes every caller's data."""

import base64
import json

from api.routers.api.v1 import caller_user_id


def _jwt(sub: str) -> str:
    def enc(payload: dict) -> str:
        raw = json.dumps(payload).encode()
        return base64.urlsafe_b64encode(raw).rstrip(b"=").decode()

    return f"{enc({'alg': 'RS256'})}.{enc({'sub': sub})}.signature"


def test_jwt_subject_wins() -> None:
    assert caller_user_id(_jwt("user-123")) == "user-123"


def test_non_jwt_token_is_hashed_stably() -> None:
    token = "opaque-token-value"
    first = caller_user_id(token)
    assert first.startswith("sha256:")
    assert first == caller_user_id(token)


def test_jwt_without_subject_falls_back_to_hash() -> None:
    def enc(payload: dict) -> str:
        raw = json.dumps(payload).encode()
        return base64.urlsafe_b64encode(raw).rstrip(b"=").decode()

    token = f"{enc({'alg': 'none'})}.{enc({'iss': 'x'})}."
    assert caller_user_id(token).startswith("sha256:")
