"""In-memory profile settings store (NS-37).

SQL persistence can replace this later; memory keeps TestFlight / unit tests
light while still giving authenticated clients a round-trip API.
"""

from __future__ import annotations

import threading
from dataclasses import dataclass
from uuid import UUID


@dataclass
class ProfileSettings:
    locale: str = "zh-TW"
    appearance: str = "dark"


class MemoryProfileSettingsRepository:
    """Thread-safe per-user preference map."""

    def __init__(self) -> None:
        self._lock = threading.Lock()
        self._by_user: dict[UUID, ProfileSettings] = {}

    def clear(self) -> None:
        with self._lock:
            self._by_user.clear()

    def get(self, user_id: UUID) -> ProfileSettings:
        with self._lock:
            return self._by_user.get(user_id, ProfileSettings())

    def upsert(
        self,
        user_id: UUID,
        *,
        locale: str | None = None,
        appearance: str | None = None,
    ) -> ProfileSettings:
        with self._lock:
            current = self._by_user.get(user_id, ProfileSettings())
            updated = ProfileSettings(
                locale=locale if locale is not None else current.locale,
                appearance=appearance if appearance is not None else current.appearance,
            )
            self._by_user[user_id] = updated
            return updated


_REPO = MemoryProfileSettingsRepository()


def get_profile_settings_repo() -> MemoryProfileSettingsRepository:
    return _REPO


def reset_profile_settings_repo() -> None:
    _REPO.clear()
