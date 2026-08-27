"""FastAPI auth dependencies — Bearer JWT → current user."""

from __future__ import annotations

from typing import Annotated

from fastapi import Depends, HTTPException, status
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer

from app.auth.service import AuthService, AuthUser, get_auth_service

_bearer = HTTPBearer(auto_error=False)


def get_current_user(
    credentials: Annotated[HTTPAuthorizationCredentials | None, Depends(_bearer)],
    auth: Annotated[AuthService, Depends(get_auth_service)],
) -> AuthUser | None:
    """Return the authenticated user, or ``None`` when no Bearer token is present."""
    if credentials is None or credentials.scheme.lower() != "bearer":
        return None
    try:
        return auth.user_from_token(credentials.credentials)
    except PermissionError:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Invalid or expired token",
            headers={"WWW-Authenticate": "Bearer"},
        ) from None


def require_user(
    user: Annotated[AuthUser | None, Depends(get_current_user)],
) -> AuthUser:
    """Require a valid Bearer JWT; reject unauthenticated calls with 401."""
    if user is None:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Authentication required",
            headers={"WWW-Authenticate": "Bearer"},
        )
    return user
