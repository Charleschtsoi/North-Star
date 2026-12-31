"""Push notification API schemas (NS-34 / NS-61)."""

from __future__ import annotations

from typing import Literal

from pydantic import BaseModel, Field


class DeviceRegistrationRequest(BaseModel):
    """Register or refresh an APNs device token."""

    apns_token: str = Field(..., min_length=8, max_length=256)
    timezone: str = Field(
        default="Asia/Taipei",
        min_length=1,
        max_length=64,
        description="IANA timezone for local morning / evening delivery.",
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
    """Update daily push opt-in + ethical cadence prefs (NS-61 / NS-87)."""

    daily_push_enabled: bool | None = None
    evening_wind_down_enabled: bool | None = None
    quiet_hours_start: str | None = Field(
        default=None,
        description="Local quiet-hours start, e.g. '22:00' (default).",
    )
    quiet_hours_end: str | None = Field(
        default=None,
        description="Local quiet-hours end, e.g. '07:00' (default).",
    )
    morning_send_time: str | None = Field(
        default=None,
        description="Local morning ritual clock HH:MM (default 08:00; NS-87).",
    )
    first_guidance_eligible_at: str | None = Field(
        default=None,
        max_length=64,
        description=(
            "NS-156 — ISO-8601 instant; morning APNs must not fire before this "
            "(next ritual window after Allow)."
        ),
    )
    opt_out_reason: str | None = Field(
        default=None,
        max_length=128,
        description="Optional reason when disabling pushes (analytics).",
    )


class PushPreferencesResponse(BaseModel):
    daily_push_enabled: bool
    timezone: str | None = None
    has_device_token: bool = False
    evening_wind_down_enabled: bool = False
    quiet_hours_start: str = "22:00"
    quiet_hours_end: str = "07:00"
    morning_send_time: str = "08:00"
    first_guidance_eligible_at: str | None = None
    mute_until: str | None = None
    pause_until: str | None = None
    opt_out_reason: str | None = None
    cooldown_active: bool = False
    morning_ignore_streak: int = 0


class MutePushRequest(BaseModel):
    """One-tap mute from notification actions (NS-61)."""

    duration: Literal["24h", "7d"]
    reason: str | None = Field(default=None, max_length=128)


class MutePushResponse(BaseModel):
    mute_until: str
    duration: Literal["24h", "7d"]
    daily_push_enabled: bool = True


class PausePushRequest(BaseModel):
    """Intentional Pause ritual (NS-70) — finite agency mute overlay."""

    duration: Literal["3d", "7d", "14d"] | None = Field(
        default=None,
        description="Preset Pause length (3 / 7 / 14 days).",
    )
    pause_until: str | None = Field(
        default=None,
        description="Absolute ISO-8601 end (自訂結束日); mutually exclusive with duration.",
    )
    reason: str | None = Field(default=None, max_length=128)


class PausePushResponse(BaseModel):
    pause_until: str | None = None
    daily_push_enabled: bool = True


class RitualDoneRequest(BaseModel):
    """NS-100 — client reports ritual-done for today's local civil day."""

    day_key: str = Field(
        ...,
        min_length=8,
        max_length=16,
        description="Local civil day yyyy-MM-dd in the user's timezone.",
    )
    signal: Literal["daily_open", "ritual_complete"] = Field(
        ...,
        description="Which ritual-done event fired (daily_open or 「今日已讀」).",
    )
    timezone: str | None = Field(
        default=None,
        max_length=64,
        description="Optional IANA timezone hint (device TZ).",
    )


class RitualDoneResponse(BaseModel):
    ritual_done_on: str
    signal: str


class CooldownSyncRequest(BaseModel):
    """NS-114 — sync morning ignore streak / auto-cooldown from the client."""

    cooldown_active: bool
    morning_ignore_streak: int = Field(default=0, ge=0, le=365)
    day_key: str | None = Field(
        default=None,
        max_length=16,
        description="Local civil day yyyy-MM-dd related to this sync.",
    )
    signal: str | None = Field(
        default=None,
        max_length=64,
        description=(
            "dismissed | no_open | enter | exit | daily_open | "
            "profile_notifications | master_toggle | resume_cta"
        ),
    )
    timezone: str | None = Field(default=None, max_length=64)


class CooldownSyncResponse(BaseModel):
    cooldown_active: bool
    morning_ignore_streak: int
    daily_push_enabled: bool = True


class ReactivationQuietSyncRequest(BaseModel):
    """NS-153 — sync reactivation quiet after ignored 節氣 / dormant touches."""

    quiet_active: bool
    ignore_streak: int = Field(default=0, ge=0, le=365)
    touch_id: str | None = Field(
        default=None,
        max_length=128,
        description="Stable reactivation touch id (e.g. 節氣 term_id).",
    )
    signal: str | None = Field(
        default=None,
        max_length=64,
        description=(
            "dismissed | no_open | enter | exit | daily_open | resume_cta"
        ),
    )
    timezone: str | None = Field(default=None, max_length=64)


class ReactivationQuietSyncResponse(BaseModel):
    quiet_active: bool
    ignore_streak: int
    daily_push_enabled: bool = True
