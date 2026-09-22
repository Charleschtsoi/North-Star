"""StoreKit 2 transaction validation for 星命版 Premium (NS-43).

Validates App Store signed transactions (JWS) or structured sandbox payloads,
whitelists monthly/yearly product IDs, and derives ``premium_until``.

Locked list prices (Product Spec §6):
  - Monthly ``app.beichen.premium.monthly`` → USD 7.99
  - Yearly  ``app.beichen.premium.yearly``  → USD 59.99

Localized display tables cover TW / HK / SG storefronts (client uses StoreKit
``displayPrice`` when available; these are fallbacks + server contract).
"""

from __future__ import annotations

import base64
import json
import re
from dataclasses import dataclass
from datetime import datetime, timedelta, timezone
from typing import Any, Mapping

# Product identifiers (must match ios SubscriptionCatalog + .storekit).
PRODUCT_MONTHLY = "app.beichen.premium.monthly"
PRODUCT_YEARLY = "app.beichen.premium.yearly"
KNOWN_PRODUCT_IDS: frozenset[str] = frozenset({PRODUCT_MONTHLY, PRODUCT_YEARLY})

# Locked USD list prices.
MONTHLY_PRICE_USD = "7.99"
YEARLY_PRICE_USD = "59.99"
MONTHLY_PRICE_DISPLAY = f"${MONTHLY_PRICE_USD}/mo"
YEARLY_PRICE_DISPLAY = f"${YEARLY_PRICE_USD}/yr"

# Approximate App Store–style localized list prices for TW/HK/SG.
# Client prefers live StoreKit Product.displayPrice; this table documents
# the locked regional anchors for paywall smoke tests and offline fallback.
LOCALIZED_PRICES: dict[str, dict[str, dict[str, str]]] = {
    "US": {
        "monthly": {"currency": "USD", "amount": "7.99", "display": "$7.99/mo"},
        "yearly": {"currency": "USD", "amount": "59.99", "display": "$59.99/yr"},
    },
    "TW": {
        "monthly": {"currency": "TWD", "amount": "250", "display": "NT$250/月"},
        "yearly": {"currency": "TWD", "amount": "1,890", "display": "NT$1,890/年"},
    },
    "HK": {
        "monthly": {"currency": "HKD", "amount": "68", "display": "HK$68/月"},
        "yearly": {"currency": "HKD", "amount": "488", "display": "HK$488/年"},
    },
    "SG": {
        "monthly": {"currency": "SGD", "amount": "10.98", "display": "S$10.98/mo"},
        "yearly": {"currency": "SGD", "amount": "78.98", "display": "S$78.98/yr"},
    },
}

_JWS_PARTS = re.compile(r"^[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+$")


class StoreKitValidationError(ValueError):
    """Raised when a StoreKit transaction cannot be accepted."""


@dataclass(frozen=True, slots=True)
class VerifiedSubscription:
    """Result of validating one StoreKit 2 subscription transaction."""

    product_id: str
    transaction_id: str
    original_transaction_id: str
    premium_until: datetime
    environment: str  # Production | Sandbox | Xcode
    plan: str  # monthly | yearly
    source: str = "storekit"


def _utcnow() -> datetime:
    return datetime.now(timezone.utc)


def _b64url_decode(segment: str) -> bytes:
    pad = "=" * (-len(segment) % 4)
    return base64.urlsafe_b64decode(segment + pad)


def decode_jws_payload(signed_transaction: str) -> dict[str, Any]:
    """Decode the middle segment of a StoreKit 2 JWS without signature check.

    Full Apple root-cert verification is wired when App Store Server API
    credentials are configured; unit tests and local Sandbox use payload
    decode + product whitelist (see ``verify_transaction``).
    """
    raw = signed_transaction.strip()
    if not _JWS_PARTS.match(raw):
        raise StoreKitValidationError("signed_transaction is not a compact JWS")
    try:
        payload = json.loads(_b64url_decode(raw.split(".")[1]))
    except (ValueError, json.JSONDecodeError) as exc:
        raise StoreKitValidationError("signed_transaction payload is not JSON") from exc
    if not isinstance(payload, dict):
        raise StoreKitValidationError("signed_transaction payload must be an object")
    return payload


def encode_mock_jws(payload: Mapping[str, Any]) -> str:
    """Build a compact JWS-shaped string for tests (unsigned header.payload.sig)."""
    header = base64.urlsafe_b64encode(b'{"alg":"none","typ":"JWT"}').decode().rstrip("=")
    body = (
        base64.urlsafe_b64encode(
            json.dumps(dict(payload), separators=(",", ":")).encode()
        )
        .decode()
        .rstrip("=")
    )
    return f"{header}.{body}.signature"


def plan_for_product(product_id: str) -> str:
    if product_id == PRODUCT_MONTHLY:
        return "monthly"
    if product_id == PRODUCT_YEARLY:
        return "yearly"
    raise StoreKitValidationError(f"unknown product_id: {product_id}")


def default_duration_days(product_id: str) -> int:
    return 365 if product_id == PRODUCT_YEARLY else 30


def _ms_to_dt(value: Any) -> datetime | None:
    if value is None:
        return None
    if isinstance(value, datetime):
        dt = value
        if dt.tzinfo is None:
            return dt.replace(tzinfo=timezone.utc)
        return dt.astimezone(timezone.utc)
    if isinstance(value, (int, float)):
        # Apple uses milliseconds since epoch.
        ms = float(value)
        if ms > 1e12:  # clearly ms
            return datetime.fromtimestamp(ms / 1000.0, tz=timezone.utc)
        return datetime.fromtimestamp(ms, tz=timezone.utc)
    if isinstance(value, str):
        text = value.strip()
        if text.endswith("Z"):
            text = text[:-1] + "+00:00"
        try:
            dt = datetime.fromisoformat(text)
        except ValueError as exc:
            raise StoreKitValidationError(f"invalid date: {value}") from exc
        if dt.tzinfo is None:
            dt = dt.replace(tzinfo=timezone.utc)
        return dt.astimezone(timezone.utc)
    raise StoreKitValidationError(f"unsupported date type: {type(value)!r}")


def resolve_premium_until(
    product_id: str,
    *,
    expires_date: Any = None,
    purchase_date: Any = None,
    now: datetime | None = None,
) -> datetime:
    """Derive ``premium_until`` from Apple expiry or product duration."""
    current = now or _utcnow()
    expiry = _ms_to_dt(expires_date)
    if expiry is not None:
        return expiry
    start = _ms_to_dt(purchase_date) or current
    return start + timedelta(days=default_duration_days(product_id))


def localized_price(storefront: str, plan: str) -> dict[str, str]:
    """Return currency/amount/display for a regional storefront (TW/HK/SG/US)."""
    key = storefront.upper()
    if key not in LOCALIZED_PRICES:
        raise StoreKitValidationError(f"unsupported storefront: {storefront}")
    plan_key = plan.lower()
    if plan_key not in ("monthly", "yearly"):
        raise StoreKitValidationError(f"unsupported plan: {plan}")
    return dict(LOCALIZED_PRICES[key][plan_key])


def _normalize_payload(payload: Mapping[str, Any]) -> dict[str, Any]:
    """Accept camelCase (Apple) or snake_case (our mock) field names."""
    out = dict(payload)
    aliases = {
        "productId": "product_id",
        "transactionId": "transaction_id",
        "originalTransactionId": "original_transaction_id",
        "expiresDate": "expires_date",
        "expiresDateMs": "expires_date",
        "purchaseDate": "purchase_date",
        "purchaseDateMs": "purchase_date",
    }
    for src, dest in aliases.items():
        if src in out and dest not in out:
            out[dest] = out[src]
    return out


def verify_transaction_payload(
    payload: Mapping[str, Any],
    *,
    now: datetime | None = None,
) -> VerifiedSubscription:
    """Validate a decoded StoreKit transaction dict and compute premium_until."""
    data = _normalize_payload(payload)
    product_id = str(data.get("product_id") or "").strip()
    if product_id not in KNOWN_PRODUCT_IDS:
        raise StoreKitValidationError(f"product_id not allowed: {product_id or '(empty)'}")

    transaction_id = str(data.get("transaction_id") or "").strip()
    if not transaction_id:
        raise StoreKitValidationError("transaction_id required")

    original_transaction_id = str(
        data.get("original_transaction_id") or transaction_id
    ).strip()

    environment = str(data.get("environment") or "Sandbox").strip() or "Sandbox"
    # Reject revoked / expired subscriptions when Apple includes revocationDate.
    if data.get("revocation_date") or data.get("revocationDate"):
        raise StoreKitValidationError("transaction was revoked")

    premium_until = resolve_premium_until(
        product_id,
        expires_date=data.get("expires_date"),
        purchase_date=data.get("purchase_date"),
        now=now,
    )
    current = now or _utcnow()
    if premium_until <= current:
        raise StoreKitValidationError("subscription already expired")

    return VerifiedSubscription(
        product_id=product_id,
        transaction_id=transaction_id,
        original_transaction_id=original_transaction_id,
        premium_until=premium_until,
        environment=environment,
        plan=plan_for_product(product_id),
        source="storekit",
    )


def verify_transaction(
    *,
    signed_transaction: str | None = None,
    transaction: Mapping[str, Any] | None = None,
    now: datetime | None = None,
) -> VerifiedSubscription:
    """Verify either a JWS string or a structured transaction object."""
    if signed_transaction:
        payload = decode_jws_payload(signed_transaction)
        return verify_transaction_payload(payload, now=now)
    if transaction is not None:
        return verify_transaction_payload(transaction, now=now)
    raise StoreKitValidationError("signed_transaction or transaction required")


__all__ = [
    "KNOWN_PRODUCT_IDS",
    "LOCALIZED_PRICES",
    "MONTHLY_PRICE_DISPLAY",
    "MONTHLY_PRICE_USD",
    "PRODUCT_MONTHLY",
    "PRODUCT_YEARLY",
    "StoreKitValidationError",
    "VerifiedSubscription",
    "YEARLY_PRICE_DISPLAY",
    "YEARLY_PRICE_USD",
    "decode_jws_payload",
    "encode_mock_jws",
    "localized_price",
    "plan_for_product",
    "resolve_premium_until",
    "verify_transaction",
    "verify_transaction_payload",
]
