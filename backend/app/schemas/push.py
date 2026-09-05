"""Push notification API schemas (NS-34)."""

from __future__ import annotations

from pydantic import BaseModel, Field


class DeviceRegistrationRequest(BaseModel):
    """Register or refresh an APNs device token."""

    apns_token: str = Field(..., min_length=8, max_length=256)
    timezone: str = Field(
        default="Asia/Taipei",
        min_length=1,
        max_length=64,
        description="IANA timezone for ~08:00 local morning delivery.",
    )
    environment: str = Field(
        default="sandbox",
        pattern="^(sandbox|production)$",
        description="APNs environment.",
    )
    daily_push_enabled: bool = True


class DeviceRegistrationResponse(BaseModel):
    ok: bool = True
    daily_push_enabled: bool
    timezone: str


class PushPreferencesRequest(BaseModel):
    """Update daily morning push opt-in."""

    daily_push_enabled: bool


class PushPreferencesResponse(BaseModel):
    daily_push_enabled: bool
    timezone: str | None = None
    has_device_token: bool = False

