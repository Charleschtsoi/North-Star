"""Push interruption-level policy (NS-142).

Apple interruption levels: passive / active / time-sensitive / critical.
Daily morning + evening guidance defaults to **passive** so Focus / Sleep /
Reduce Interruptions are respected. Time Sensitive and Critical are banned
for guidance categories — life guidance is leisure information, not a
delivery or medical emergency.
"""

from __future__ import annotations

import logging
from enum import Enum
from typing import Final

logger = logging.getLogger(__name__)

# APNs ``aps.interruption-level`` string values (Apple Push Notification service).
PASSIVE: Final = "passive"
ACTIVE: Final = "active"
TIME_SENSITIVE: Final = "time-sensitive"
CRITICAL: Final = "critical"

GUIDANCE_CATEGORIES: Final[frozenset[str]] = frozenset(
    {
        "daily_morning",
        "daily_evening",
        "morning",
        "evening",
        "guidance",
        "jin_yi_ju",
    }
)

BANNED_FOR_GUIDANCE: Final[frozenset[str]] = frozenset({TIME_SENSITIVE, CRITICAL})


class PushInterruptionLevel(str, Enum):
    """Apple interruption levels used by 北辰 push send paths."""

    PASSIVE = PASSIVE
    ACTIVE = ACTIVE
    TIME_SENSITIVE = TIME_SENSITIVE
    CRITICAL = CRITICAL


class PushInterruptionPolicy:
    """Maps guidance categories → interruption level (NS-142).

    Default for Daily morning + evening guidance is ``passive``.
    ``active`` is reserved for a future product decision and still never
    upgrades to Time Sensitive / Critical for guidance.
    """

    DEFAULT_GUIDANCE = PushInterruptionLevel.PASSIVE

    @classmethod
    def level_for(
        cls,
        *,
        category: str | None = None,
        slot: str | None = None,
        push_type: str | None = None,
    ) -> PushInterruptionLevel:
        """Return the interruption level for a send.

        Morning / evening guidance always resolve to Passive today.
        Non-guidance categories (future 合盤 invites) are out of scope and
        also return Passive until a separate story owns them.
        """
        keys = {
            (category or "").strip().lower(),
            (slot or "").strip().lower(),
            (push_type or "").strip().lower(),
        }
        keys.discard("")
        # All current guidance paths → passive.
        if keys & GUIDANCE_CATEGORIES or not keys:
            return cls.DEFAULT_GUIDANCE
        # Unknown future categories still default calm until product proves need.
        return cls.DEFAULT_GUIDANCE

    @classmethod
    def apns_value(cls, level: PushInterruptionLevel | str) -> str:
        """Normalize to the APNs ``interruption-level`` string."""
        if isinstance(level, PushInterruptionLevel):
            return level.value
        raw = (level or "").strip().lower()
        for candidate in PushInterruptionLevel:
            if candidate.value == raw:
                return candidate.value
        return cls.DEFAULT_GUIDANCE.value

    @classmethod
    def is_banned_for_guidance(cls, level: PushInterruptionLevel | str) -> bool:
        """True when level must never ship on Daily / evening guidance."""
        return cls.apns_value(level) in BANNED_FOR_GUIDANCE

    @classmethod
    def assert_guidance_safe(cls, level: PushInterruptionLevel | str) -> str:
        """Return a safe APNs value; alert + coerce if guidance is mis-tagged.

        Analytics / ops: log ``push_interruption_level_alert`` when a send path
        attempts time-sensitive or critical for guidance.
        """
        value = cls.apns_value(level)
        if value in BANNED_FOR_GUIDANCE:
            logger.error(
                "push_interruption_level_alert level=%s action=coerce_to_passive "
                "reason=guidance_ban",
                value,
            )
            return cls.DEFAULT_GUIDANCE.value
        return value

    @classmethod
    def build_aps_alert_fields(
        cls,
        *,
        category: str | None = None,
        slot: str | None = None,
        push_type: str | None = None,
        requested: str | None = None,
    ) -> dict[str, str]:
        """Fields merged into the APNs ``aps`` dictionary.

        Always sets ``interruption-level`` explicitly (never rely on silent
        Active default).
        """
        if requested is not None:
            level = cls.assert_guidance_safe(requested)
        else:
            level = cls.apns_value(
                cls.level_for(category=category, slot=slot, push_type=push_type)
            )
        return {"interruption-level": level}
