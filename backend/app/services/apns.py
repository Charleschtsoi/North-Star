"""APNs client — send morning pushes (NS-34).

Production uses the HTTP/2 APNs API when credentials are configured.
Unit tests inject :class:`MemoryAPNsClient` so no network / certs are required.
"""

from __future__ import annotations

import logging
from dataclasses import dataclass, field
from typing import Any, Protocol

logger = logging.getLogger(__name__)


@dataclass(frozen=True, slots=True)
class APNsMessage:
    """One alert push destined for a device token.

    NS-142: ``interruption_level`` always maps to APNs ``aps.interruption-level``
    (default ``passive`` for Daily / evening guidance — never omit).
    """

    device_token: str
    title: str
    body: str
    payload: dict[str, Any] = field(default_factory=dict)
    environment: str = "sandbox"
    category: str | None = None
    interruption_level: str = "passive"


@dataclass(frozen=True, slots=True)
class APNsSendResult:
    ok: bool
    device_token: str
    detail: str = ""


class APNsClient(Protocol):
    def send(self, message: APNsMessage) -> APNsSendResult: ...


class MemoryAPNsClient:
    """In-memory APNs recorder for tests and local dev without certs."""

    def __init__(self) -> None:
        self.sent: list[APNsMessage] = []

    def send(self, message: APNsMessage) -> APNsSendResult:
        self.sent.append(message)
        logger.info(
            "apns_memory_send token=%s… title=%s",
            message.device_token[:12],
            message.title,
        )
        return APNsSendResult(ok=True, device_token=message.device_token, detail="memory")

    def clear(self) -> None:
        self.sent.clear()


class LoggingAPNsClient:
    """Log-only client used when APNs credentials are not configured."""

    def send(self, message: APNsMessage) -> APNsSendResult:
        logger.info(
            "apns_log_only env=%s token=%s… title=%s body=%s",
            message.environment,
            message.device_token[:12],
            message.title,
            message.body[:80],
        )
        return APNsSendResult(ok=True, device_token=message.device_token, detail="logged")


_CLIENT: APNsClient | None = None


def get_apns_client() -> APNsClient:
    """Return the process-wide APNs client (log-only unless overridden)."""
    global _CLIENT
    if _CLIENT is None:
        _CLIENT = LoggingAPNsClient()
    return _CLIENT


def set_apns_client(client: APNsClient | None) -> None:
    """Override the APNs client (tests)."""
    global _CLIENT
    _CLIENT = client


def reset_apns_client() -> None:
    set_apns_client(None)
