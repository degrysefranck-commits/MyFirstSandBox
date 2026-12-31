"""The coaching API v1. Every route needs a caller signed in through the Apps gateway."""

import base64
import binascii
import hashlib
import json

from fastapi import HTTPException, Request, params, status
from mistralai_capabilities.apps.tokens import token_from


def caller_user_id(token: str) -> str:
    """A stable id for the user behind a gateway token.

    The gateway token is a JWT: read its ``sub`` claim. When it is not one, hash
    the raw token instead, so the id stays stable for that token either way.
    """
    try:
        payload = token.split(".")[1]
        claims = json.loads(base64.urlsafe_b64decode(payload + "=" * (-len(payload) % 4)))
        sub = claims.get("sub")
        if sub:
            return str(sub)
    except (IndexError, ValueError, binascii.Error):
        pass
    return "sha256:" + hashlib.sha256(token.encode()).hexdigest()


def require_caller(request: Request) -> str:
    """The signed-in caller's user id, or 401 when the request bypassed the gateway."""
    token = token_from(request.headers)
    if not token:
        raise HTTPException(status.HTTP_401_UNAUTHORIZED, "Call this API through the app's gateway")
    return caller_user_id(token)


dependencies: tuple[params.Depends, ...] = (params.Depends(require_caller),)
