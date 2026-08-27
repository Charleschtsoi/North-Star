"""Sign in with Apple identity-token verification.

Modes
-----
- ``mock`` (default in ``APP_ENV=dev``): accept deterministic mock tokens for
  unit tests and Simulator flows without Apple JWKS.
- ``live``: verify against Apple's JWKS (``https://appleid.apple.com/auth/keys``).

Mock identity token format (base64url JSON after ``mock.`` prefix is optional)::

    mock.<apple_sub>[.<email>]

Example: ``mock.001234.user@privaterelay.appleid.com``
"""

from __future__ import annotations

from dataclasses import dataclass
from functools import lru_cache
from typing import Any

import httpx
import jwt
from jwt import PyJWKClient

from app.config import Settings, get_settings

APPLE_ISSUER = "https://appleid.apple.com"
APPLE_JWKS_URL = "https://appleid.apple.com/auth/keys"


class AppleAuthError(Exception):
    """Apple identity token rejected."""


@dataclass(frozen=True, slots=True)
class AppleIdentity:
    """Verified claims from an Apple identity token (身分識別)."""

    sub: str
    email: str | None = None
    email_verified: bool | None = None
    is_private_email: bool | None = None
    raw: dict[str, Any] | None = None


def _parse_mock_token(identity_token: str) -> AppleIdentity:
    """Parse ``mock.<sub>[.<email>]`` tokens used in tests / Simulator."""
    if not identity_token.startswith("mock."):
        raise AppleAuthError("mock mode requires identity_token starting with 'mock.'")
    rest = identity_token[len("mock.") :]
    if not rest:
        raise AppleAuthError("mock token missing apple_sub")
    parts = rest.split(".", 1)
    sub = parts[0].strip()
    if not sub:
        raise AppleAuthError("mock token missing apple_sub")
    email = parts[1].strip() if len(parts) == 2 else None
    if email == "":
        email = None
    return AppleIdentity(sub=sub, email=email, email_verified=True if email else None)


@lru_cache
def _jwks_client(url: str = APPLE_JWKS_URL) -> PyJWKClient:
    return PyJWKClient(url, cache_keys=True, lifespan=3600)


def verify_apple_identity_token(
    identity_token: str,
    *,
    settings: Settings | None = None,
    jwks_client: PyJWKClient | None = None,
) -> AppleIdentity:
    """Verify an Apple identity token and return stable ``sub`` + optional email."""
    cfg = settings or get_settings()
    mode = (cfg.apple_auth_mode or "mock").strip().lower()

    if mode == "mock":
        return _parse_mock_token(identity_token)

    if mode != "live":
        raise AppleAuthError(f"unsupported apple_auth_mode: {mode}")

    audience = cfg.apple_client_id
    if not audience:
        raise AppleAuthError("APPLE_CLIENT_ID is required when apple_auth_mode=live")

    client = jwks_client or _jwks_client()
    try:
        signing_key = client.get_signing_key_from_jwt(identity_token)
        payload = jwt.decode(
            identity_token,
            signing_key.key,
            algorithms=["RS256"],
            audience=audience,
            issuer=APPLE_ISSUER,
            options={"require": ["sub", "iss", "aud", "exp"]},
        )
    except (jwt.PyJWTError, httpx.HTTPError) as exc:
        raise AppleAuthError(str(exc)) from exc

    email = payload.get("email")
    email_verified_raw = payload.get("email_verified")
    email_verified: bool | None
    if isinstance(email_verified_raw, bool):
        email_verified = email_verified_raw
    elif isinstance(email_verified_raw, str):
        email_verified = email_verified_raw.lower() == "true"
    else:
        email_verified = None

    is_private_raw = payload.get("is_private_email")
    is_private: bool | None
    if isinstance(is_private_raw, bool):
        is_private = is_private_raw
    elif isinstance(is_private_raw, str):
        is_private = is_private_raw.lower() == "true"
    else:
        is_private = None

    return AppleIdentity(
        sub=str(payload["sub"]),
        email=str(email) if email else None,
        email_verified=email_verified,
        is_private_email=is_private,
        raw=dict(payload),
    )


def reset_apple_jwks_cache() -> None:
    _jwks_client.cache_clear()
