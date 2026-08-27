"""Stretch stub — Firebase Auth wrapper for Google / WeChat later (NS-04).

Real Firebase Admin / client wiring is intentionally deferred. Call sites should
depend on :class:`FirebaseAuthWrapper` so Google/WeChat can plug in without
rewriting Sign in with Apple.
"""

from __future__ import annotations

from dataclasses import dataclass
from typing import Literal, Protocol


Provider = Literal["google", "wechat", "apple", "anonymous"]


@dataclass(frozen=True, slots=True)
class FederatedIdentity:
    """Normalized identity from a third-party IdP."""

    provider: Provider
    subject: str
    email: str | None = None
    display_name: str | None = None


class FirebaseAuthWrapper(Protocol):
    """Future Firebase Auth façade (Google / WeChat / Apple federation)."""

    def is_configured(self) -> bool:
        """Return True when Firebase credentials are present."""

    def verify_id_token(self, id_token: str) -> FederatedIdentity:
        """Verify a Firebase ID token and map to :class:`FederatedIdentity`."""


class StubFirebaseAuthWrapper:
    """No-op stub — ready for Google/WeChat once Firebase is provisioned."""

    def __init__(self, *, project_id: str | None = None) -> None:
        self.project_id = project_id

    def is_configured(self) -> bool:
        return bool(self.project_id)

    def verify_id_token(self, id_token: str) -> FederatedIdentity:
        raise NotImplementedError(
            "Firebase Auth is not configured yet. Use Sign in with Apple "
            "(POST /auth/apple). Google/WeChat will land behind this wrapper."
        )


def get_firebase_auth_wrapper() -> StubFirebaseAuthWrapper:
    from app.config import get_settings

    settings = get_settings()
    return StubFirebaseAuthWrapper(project_id=settings.firebase_project_id or None)
