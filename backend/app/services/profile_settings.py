"""In-memory profile settings store (NS-37 / NS-48).

SQL persistence can replace this later; memory keeps TestFlight / unit tests
light while still giving authenticated clients a round-trip API.
"""

from __future__ import annotations

import threading
from copy import deepcopy
from dataclasses import dataclass, field
from typing import Any
from uuid import UUID

from engine.ziwei.sihua import DEFAULT_SCHOOL, default_custom_table, normalize_custom_table


@dataclass
class ProfileSettings:
    locale: str = "zh-TW"
    appearance: str = "dark"
    sihua_school: str = DEFAULT_SCHOOL
    sihua_custom_table: dict[str, dict[str, str]] | None = field(default=None)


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
            current = self._by_user.get(user_id, ProfileSettings())
            return ProfileSettings(
                locale=current.locale,
                appearance=current.appearance,
                sihua_school=current.sihua_school,
                sihua_custom_table=deepcopy(current.sihua_custom_table),
            )

    def upsert(
        self,
        user_id: UUID,
        *,
        locale: str | None = None,
        appearance: str | None = None,
        sihua_school: str | None = None,
        sihua_custom_table: dict[str, Any] | None = None,
        clear_custom_table: bool = False,
    ) -> ProfileSettings:
        with self._lock:
            current = self._by_user.get(user_id, ProfileSettings())
            school = sihua_school if sihua_school is not None else current.sihua_school
            if clear_custom_table:
                custom = None
            elif sihua_custom_table is not None:
                custom = normalize_custom_table(sihua_custom_table)
            else:
                custom = deepcopy(current.sihua_custom_table)

            # Selecting custom without a table seeds from 中州派.
            if school == "custom" and custom is None:
                custom = default_custom_table()

            updated = ProfileSettings(
                locale=locale if locale is not None else current.locale,
                appearance=appearance if appearance is not None else current.appearance,
                sihua_school=school,
                sihua_custom_table=custom,
            )
            self._by_user[user_id] = updated
            return ProfileSettings(
                locale=updated.locale,
                appearance=updated.appearance,
                sihua_school=updated.sihua_school,
                sihua_custom_table=deepcopy(updated.sihua_custom_table),
            )


_REPO = MemoryProfileSettingsRepository()


def get_profile_settings_repo() -> MemoryProfileSettingsRepository:
    return _REPO


def reset_profile_settings_repo() -> None:
    _REPO.clear()
