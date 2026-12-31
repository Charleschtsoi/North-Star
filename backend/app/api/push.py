"""Push notification HTTP API — device + ethical cadence prefs (NS-34 / NS-61)."""

from __future__ import annotations

import logging
from typing import Annotated

from fastapi import APIRouter, Depends, HTTPException, status

from app.auth.deps import require_user
from app.auth.service import AuthUser
from app.schemas.push import (
    CooldownSyncRequest,
    CooldownSyncResponse,
    DeviceRegistrationRequest,
    DeviceRegistrationResponse,
    MutePushRequest,
    MutePushResponse,
    PausePushRequest,
    PausePushResponse,
    PushPreferencesRequest,
    PushPreferencesResponse,
    ReactivationQuietSyncRequest,
    ReactivationQuietSyncResponse,
    RitualDoneRequest,
    RitualDoneResponse,
)
from app.services.push_cadence import (
    DEFAULT_QUIET_END_HOUR,
    DEFAULT_QUIET_START_HOUR,
    MORNING_HOUR,
    clamp_morning_send_hour,
    format_hhmm,
    format_hour,
    mute_until_iso,
    parse_hhmm,
    parse_hour,
    pause_until_iso,
)
from app.services.push_dispatch import MemoryPushDeviceRepository, normalize_timezone

logger = logging.getLogger(__name__)

router = APIRouter(prefix="/push", tags=["push"])

_MEMORY_DEVICES = MemoryPushDeviceRepository()


def get_push_device_repo() -> MemoryPushDeviceRepository:
    """Return the in-memory device repo (SQL persistence can replace later)."""
    return _MEMORY_DEVICES


def reset_push_device_repo() -> None:
    """Clear in-memory devices (unit tests)."""
    _MEMORY_DEVICES.clear()


def _prefs_response(target) -> PushPreferencesResponse:
    return PushPreferencesResponse(
        daily_push_enabled=target.daily_push_enabled,
        timezone=target.timezone,
        has_device_token=True,
        evening_wind_down_enabled=target.evening_wind_down_enabled,
        quiet_hours_start=format_hour(target.quiet_hours_start),
        quiet_hours_end=format_hour(target.quiet_hours_end),
        morning_send_time=format_hhmm(getattr(target, "morning_send_hour", MORNING_HOUR)),
        first_guidance_eligible_at=getattr(
            target, "first_guidance_eligible_at", None
        ),
        mute_until=target.mute_until,
        pause_until=target.pause_until,
        opt_out_reason=target.opt_out_reason,
        cooldown_active=getattr(target, "cooldown_active", False),
        morning_ignore_streak=getattr(target, "morning_ignore_streak", 0),
    )


@router.put(
    "/device",
    response_model=DeviceRegistrationResponse,
    summary="Register APNs device token",
)
def register_device(
    body: DeviceRegistrationRequest,
    user: Annotated[AuthUser, Depends(require_user)],
    repo: Annotated[MemoryPushDeviceRepository, Depends(get_push_device_repo)],
) -> DeviceRegistrationResponse:
    """Upsert the caller's APNs token + timezone for local cadence delivery."""
    target = repo.upsert(
        user_id=user.id,
        apns_token=body.apns_token.strip(),
        timezone=normalize_timezone(body.timezone),
        environment=body.environment,
        daily_push_enabled=body.daily_push_enabled,
    )
    return DeviceRegistrationResponse(
        ok=True,
        daily_push_enabled=target.daily_push_enabled,
        timezone=target.timezone,
    )


@router.get(
    "/preferences",
    response_model=PushPreferencesResponse,
    summary="Get daily push preferences",
)
def get_preferences(
    user: Annotated[AuthUser, Depends(require_user)],
    repo: Annotated[MemoryPushDeviceRepository, Depends(get_push_device_repo)],
) -> PushPreferencesResponse:
    target = repo.get_preferences(user.id)
    if target is None:
        return PushPreferencesResponse(
            daily_push_enabled=False,
            timezone=None,
            has_device_token=False,
            evening_wind_down_enabled=False,
            quiet_hours_start=format_hour(DEFAULT_QUIET_START_HOUR),
            quiet_hours_end=format_hour(DEFAULT_QUIET_END_HOUR),
            morning_send_time=format_hhmm(MORNING_HOUR),
            mute_until=None,
            pause_until=None,
            opt_out_reason=None,
        )
    return _prefs_response(target)


@router.patch(
    "/preferences",
    response_model=PushPreferencesResponse,
    summary="Update daily push opt-in + cadence prefs",
)
def patch_preferences(
    body: PushPreferencesRequest,
    user: Annotated[AuthUser, Depends(require_user)],
    repo: Annotated[MemoryPushDeviceRepository, Depends(get_push_device_repo)],
) -> PushPreferencesResponse:
    quiet_start = (
        parse_hour(body.quiet_hours_start, default=DEFAULT_QUIET_START_HOUR)
        if body.quiet_hours_start is not None
        else None
    )
    quiet_end = (
        parse_hour(body.quiet_hours_end, default=DEFAULT_QUIET_END_HOUR)
        if body.quiet_hours_end is not None
        else None
    )
    morning_hour: int | None = None
    if body.morning_send_time is not None:
        raw_hour, _minute = parse_hhmm(body.morning_send_time, default_hour=MORNING_HOUR)
        # Clamp using the quiet window that will apply after this patch.
        existing = repo.get_preferences(user.id)
        q_start = quiet_start if quiet_start is not None else (
            existing.quiet_hours_start if existing is not None else DEFAULT_QUIET_START_HOUR
        )
        q_end = quiet_end if quiet_end is not None else (
            existing.quiet_hours_end if existing is not None else DEFAULT_QUIET_END_HOUR
        )
        morning_hour, _clamped = clamp_morning_send_hour(
            raw_hour, quiet_start=q_start, quiet_end=q_end
        )
    opt_out_reason = body.opt_out_reason
    if body.daily_push_enabled is False and opt_out_reason:
        logger.info(
            "push_opt_out user=%s reason=%s",
            user.id,
            opt_out_reason,
        )
    target = repo.set_preferences(
        user_id=user.id,
        daily_push_enabled=body.daily_push_enabled,
        evening_wind_down_enabled=body.evening_wind_down_enabled,
        quiet_hours_start=quiet_start,
        quiet_hours_end=quiet_end,
        morning_send_hour=morning_hour,
        opt_out_reason=opt_out_reason if body.daily_push_enabled is False else None,
        clear_mute=body.daily_push_enabled is True,
        first_guidance_eligible_at=body.first_guidance_eligible_at,
    )
    if target is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="No APNs device registered — call PUT /push/device first",
        )
    return _prefs_response(target)


@router.post(
    "/mute",
    response_model=MutePushResponse,
    summary="Mute pushes for 24h or 7d (notification action)",
)
def mute_pushes(
    body: MutePushRequest,
    user: Annotated[AuthUser, Depends(require_user)],
    repo: Annotated[MemoryPushDeviceRepository, Depends(get_push_device_repo)],
) -> MutePushResponse:
    """One-tap mute from APNs / local notification actions (NS-61)."""
    until = mute_until_iso(body.duration)
    target = repo.set_preferences(
        user_id=user.id,
        mute_until=until,
    )
    if target is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="No APNs device registered — call PUT /push/device first",
        )
    logger.info(
        "push_mute user=%s duration=%s until=%s reason=%s",
        user.id,
        body.duration,
        until,
        body.reason,
    )
    return MutePushResponse(
        mute_until=until,
        duration=body.duration,
        daily_push_enabled=target.daily_push_enabled,
    )


@router.post(
    "/pause",
    response_model=PausePushResponse,
    summary="Start intentional Pause (NS-70 agency mute)",
)
def start_pause(
    body: PausePushRequest,
    user: Annotated[AuthUser, Depends(require_user)],
    repo: Annotated[MemoryPushDeviceRepository, Depends(get_push_device_repo)],
) -> PausePushResponse:
    """Finite Pause overlay — suppresses morning + evening pushes; keeps opt-in."""
    if body.duration is None and not body.pause_until:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail="Provide duration (3d/7d/14d) or pause_until",
        )
    try:
        until = pause_until_iso(duration=body.duration, until=body.pause_until)
    except ValueError as exc:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail=str(exc),
        ) from exc
    target = repo.set_preferences(
        user_id=user.id,
        pause_until=until,
    )
    if target is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="No APNs device registered — call PUT /push/device first",
        )
    logger.info(
        "push_pause_started user=%s until=%s reason=%s",
        user.id,
        until,
        body.reason,
    )
    return PausePushResponse(
        pause_until=until,
        daily_push_enabled=target.daily_push_enabled,
    )


@router.post(
    "/pause/resume",
    response_model=PausePushResponse,
    summary="Early resume from intentional Pause (NS-70)",
)
def resume_pause(
    user: Annotated[AuthUser, Depends(require_user)],
    repo: Annotated[MemoryPushDeviceRepository, Depends(get_push_device_repo)],
) -> PausePushResponse:
    """Clear Pause without cancelling subscription or deleting chart data."""
    target = repo.set_preferences(
        user_id=user.id,
        clear_pause=True,
    )
    if target is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="No APNs device registered — call PUT /push/device first",
        )
    logger.info("push_pause_ended user=%s reason=early_resume", user.id)
    return PausePushResponse(
        pause_until=None,
        daily_push_enabled=target.daily_push_enabled,
    )


@router.post(
    "/ritual-done",
    response_model=RitualDoneResponse,
    summary="Report ritual-done for morning push suppress (NS-100)",
)
def report_ritual_done(
    body: RitualDoneRequest,
    user: Annotated[AuthUser, Depends(require_user)],
    repo: Annotated[MemoryPushDeviceRepository, Depends(get_push_device_repo)],
) -> RitualDoneResponse:
    """Mark today's ritual done so remote morning dispatch skips at send time.

    Silent — no shame / streak / FOMO substitute push is queued.
    Evening wind-down remains independent of this signal.
    """
    day_key = body.day_key.strip()
    target = repo.mark_ritual_done(
        user_id=user.id,
        day_key=day_key,
        signal=body.signal,
    )
    if target is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="No APNs device registered — call PUT /push/device first",
        )
    logger.info(
        "push_morning_suppressed_already_done user=%s day=%s signal=%s tz=%s",
        user.id,
        day_key,
        body.signal,
        body.timezone,
    )
    return RitualDoneResponse(ritual_done_on=day_key, signal=body.signal)


@router.post(
    "/cooldown",
    response_model=CooldownSyncResponse,
    summary="Sync morning ignore auto-cooldown (NS-114)",
)
def sync_cooldown(
    body: CooldownSyncRequest,
    user: Annotated[AuthUser, Depends(require_user)],
    repo: Annotated[MemoryPushDeviceRepository, Depends(get_push_device_repo)],
) -> CooldownSyncResponse:
    """Persist cooldown so remote morning dispatch skips while resting.

    Does **not** clear ``daily_push_enabled`` (permission / opt-in stays granted).
    Evening wind-down remains independent of morning cooldown.
    """
    target = repo.set_cooldown(
        user_id=user.id,
        cooldown_active=body.cooldown_active,
        morning_ignore_streak=body.morning_ignore_streak,
    )
    if target is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="No APNs device registered — call PUT /push/device first",
        )
    logger.info(
        "push_cooldown user=%s active=%s streak=%s signal=%s day=%s",
        user.id,
        body.cooldown_active,
        body.morning_ignore_streak,
        body.signal,
        body.day_key,
    )
    return CooldownSyncResponse(
        cooldown_active=target.cooldown_active,
        morning_ignore_streak=target.morning_ignore_streak,
        daily_push_enabled=target.daily_push_enabled,
    )


@router.post(
    "/reactivation-quiet",
    response_model=ReactivationQuietSyncResponse,
    summary="Sync reactivation quiet after ignored touches (NS-153)",
)
def sync_reactivation_quiet(
    body: ReactivationQuietSyncRequest,
    user: Annotated[AuthUser, Depends(require_user)],
    repo: Annotated[MemoryPushDeviceRepository, Depends(get_push_device_repo)],
) -> ReactivationQuietSyncResponse:
    """Persist reactivation quiet so dormant outbound (節氣) stays suppressed.

    Does **not** clear ``daily_push_enabled``. Morning ritual cadence remains
    governed by NS-114 cooldown independently.
    """
    target = repo.set_reactivation_quiet(
        user_id=user.id,
        quiet_active=body.quiet_active,
        ignore_streak=body.ignore_streak,
    )
    if target is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="No APNs device registered — call PUT /push/device first",
        )
    logger.info(
        "reactivation_quiet user=%s active=%s streak=%s signal=%s touch=%s",
        user.id,
        body.quiet_active,
        body.ignore_streak,
        body.signal,
        body.touch_id,
    )
    return ReactivationQuietSyncResponse(
        quiet_active=target.reactivation_quiet_active,
        ignore_streak=target.reactivation_ignore_streak,
        daily_push_enabled=target.daily_push_enabled,
    )
