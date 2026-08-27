"""Auth HTTP API — Sign in with Apple + JWT session (NS-04)."""

from __future__ import annotations

from typing import Annotated

from fastapi import APIRouter, Depends, HTTPException, status

from app.auth.apple import AppleAuthError
from app.auth.deps import require_user
from app.auth.firebase_stub import get_firebase_auth_wrapper
from app.auth.service import AuthService, AuthUser, get_auth_service
from app.schemas.auth import (
    AppleSignInRequest,
    FirebaseStubStatus,
    LogoutResponse,
    TokenResponse,
    UserResponse,
)

router = APIRouter(prefix="/auth", tags=["auth"])


def _to_user_response(user: AuthUser) -> UserResponse:
    return UserResponse(
        id=user.id,
        apple_sub=user.apple_sub,
        email=user.email,
        display_name=user.display_name,
        locale=user.locale,
        is_new=user.is_new,
    )


@router.post(
    "/apple",
    response_model=TokenResponse,
    summary="Sign in with Apple — verify identity token, upsert user, issue JWT",
)
def sign_in_with_apple(
    body: AppleSignInRequest,
    auth: Annotated[AuthService, Depends(get_auth_service)],
) -> TokenResponse:
    try:
        session = auth.login_with_apple(
            identity_token=body.identity_token,
            display_name=body.full_name,
            email_hint=body.email,
        )
    except AppleAuthError as exc:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail=f"Apple identity token rejected: {exc}",
        ) from exc
    return TokenResponse(
        access_token=session.access_token,
        token_type=session.token_type,
        expires_in=session.expires_in,
        user=_to_user_response(session.user),
    )


@router.get(
    "/me",
    response_model=UserResponse,
    summary="Current user (protected)",
)
def read_me(user: Annotated[AuthUser, Depends(require_user)]) -> UserResponse:
    """Protected route — rejects missing / invalid Bearer tokens with 401."""
    return _to_user_response(user)


@router.post(
    "/logout",
    response_model=LogoutResponse,
    summary="Logout acknowledgement (client clears local session)",
)
def logout(
    _user: Annotated[AuthUser, Depends(require_user)],
) -> LogoutResponse:
    """JWTs are stateless; clients must delete the stored access token.

    Requiring auth here confirms the caller had a valid session before clearing
    local state. Future refresh-token revocation can hook here.
    """
    return LogoutResponse()


@router.get(
    "/firebase/status",
    response_model=FirebaseStubStatus,
    summary="Stretch — Firebase Auth wrapper readiness (Google/WeChat later)",
)
def firebase_status() -> FirebaseStubStatus:
    wrapper = get_firebase_auth_wrapper()
    return FirebaseStubStatus(
        configured=wrapper.is_configured(),
        providers_ready=["apple"],
        note=(
            "StubFirebaseAuthWrapper is wired for future Google/WeChat. "
            "Sign in with Apple remains the MVP path via POST /auth/apple."
        ),
    )
