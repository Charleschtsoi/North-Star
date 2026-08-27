"""Pydantic schemas for auth endpoints (NS-04)."""

from __future__ import annotations

from uuid import UUID

from pydantic import BaseModel, ConfigDict, Field


class AppleSignInRequest(BaseModel):
    """Client payload after Sign in with Apple succeeds on device."""

    identity_token: str = Field(..., min_length=8, description="Apple identity JWT")
    authorization_code: str | None = Field(
        default=None,
        description="Optional Apple authorization code (server exchange deferred).",
    )
    email: str | None = Field(
        default=None,
        description="Email hint — Apple only returns email on first authorize.",
    )
    full_name: str | None = Field(
        default=None,
        description="Display name from ASAuthorizationAppleIDCredential (first login).",
    )


class UserResponse(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: UUID
    apple_sub: str
    email: str | None = None
    display_name: str | None = None
    locale: str = "zh-TW"
    is_new: bool = False


class TokenResponse(BaseModel):
    access_token: str
    token_type: str = "bearer"
    expires_in: int
    user: UserResponse


class LogoutResponse(BaseModel):
    ok: bool = True
    message: str = "Session cleared on client; server JWTs are short-lived."


class FirebaseStubStatus(BaseModel):
    configured: bool
    providers_ready: list[str]
    note: str
