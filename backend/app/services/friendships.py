"""In-memory friendships + chart-share permissions for 合盤 (NS-35).

MVP scope
---------
- Claim a unique username and mint a QR invite payload
- Add friend by username or QR (contacts optional / out of band)
- Free tier: at most **one** accepted friend comparison
- Mutual chart-share permission gates before dual scoring
- Dual score via :mod:`app.services.compatibility_score` (八字 + 紫微)
"""

from __future__ import annotations

import re
import secrets
import threading
from dataclasses import dataclass, field
from datetime import datetime, timezone
from typing import Any, Literal, Mapping
from uuid import UUID

from app.services.compatibility_score import (
    ChartIdentitySnapshot,
    score_dual_compatibility,
)

FREE_FRIEND_COMPARISON_LIMIT = 1
QR_PREFIX = "northstar://friend/"
_USERNAME_RE = re.compile(r"^[A-Za-z0-9_]{3,24}$")

FriendshipStatus = Literal["pending", "accepted", "rejected"]
AddFriendMethod = Literal["username", "qr"]
RelationshipCategory = Literal["愛情", "友情", "事業夥伴"]
VALID_CATEGORIES: tuple[RelationshipCategory, ...] = ("愛情", "友情", "事業夥伴")


class FriendshipError(Exception):
    """Domain error with a stable ``code`` for HTTP mapping."""

    def __init__(self, code: str, message: str) -> None:
        super().__init__(message)
        self.code = code
        self.message = message


@dataclass
class ChartSharePermission:
    """What chart slices a user opts to share with a specific friend."""

    share_summary: bool = True
    share_bazi: bool = False
    share_ziwei: bool = False

    def allows_scoring(self) -> bool:
        return self.share_summary and (self.share_bazi or self.share_ziwei)

    def to_dict(self) -> dict[str, bool]:
        return {
            "share_summary": self.share_summary,
            "share_bazi": self.share_bazi,
            "share_ziwei": self.share_ziwei,
        }


@dataclass
class FriendProfile:
    user_id: UUID
    username: str
    display_name: str | None = None
    is_premium: bool = False
    qr_token: str = ""
    chart: ChartIdentitySnapshot | None = None
    created_at: datetime = field(default_factory=lambda: datetime.now(timezone.utc))


@dataclass
class FriendshipEdge:
    requester_id: UUID
    addressee_id: UUID
    status: FriendshipStatus
    method: AddFriendMethod
    created_at: datetime = field(default_factory=lambda: datetime.now(timezone.utc))
    accepted_at: datetime | None = None


def _norm_username(raw: str) -> str:
    return raw.strip().lstrip("@")


def _pair_key(a: UUID, b: UUID) -> tuple[UUID, UUID]:
    return (a, b) if str(a) < str(b) else (b, a)


class MemoryFriendshipRepository:
    """Thread-safe in-memory store for NS-35 API + tests."""

    def __init__(self) -> None:
        self._lock = threading.Lock()
        self._profiles: dict[UUID, FriendProfile] = {}
        self._username_index: dict[str, UUID] = {}
        self._qr_index: dict[str, UUID] = {}
        self._edges: dict[tuple[UUID, UUID], FriendshipEdge] = {}
        self._permissions: dict[tuple[UUID, UUID], ChartSharePermission] = {}
        self._comparisons: dict[tuple[UUID, UUID], dict[str, Any]] = {}

    def clear(self) -> None:
        with self._lock:
            self._profiles.clear()
            self._username_index.clear()
            self._qr_index.clear()
            self._edges.clear()
            self._permissions.clear()
            self._comparisons.clear()

    def claim_username(
        self,
        user_id: UUID,
        username: str,
        *,
        display_name: str | None = None,
        is_premium: bool = False,
    ) -> FriendProfile:
        uname = _norm_username(username)
        if not _USERNAME_RE.match(uname):
            raise FriendshipError(
                "invalid_username",
                "Username must be 3–24 chars: letters, digits, underscore",
            )
        key = uname.lower()
        with self._lock:
            owner = self._username_index.get(key)
            if owner is not None and owner != user_id:
                raise FriendshipError("username_taken", f"@{uname} is already taken")

            prev = self._profiles.get(user_id)
            if prev is not None:
                self._username_index.pop(prev.username.lower(), None)
                self._qr_index.pop(prev.qr_token, None)
                qr_token = prev.qr_token or secrets.token_urlsafe(12)
                chart = prev.chart
                premium = prev.is_premium or is_premium
            else:
                qr_token = secrets.token_urlsafe(12)
                chart = None
                premium = is_premium

            profile = FriendProfile(
                user_id=user_id,
                username=uname,
                display_name=display_name,
                is_premium=premium,
                qr_token=qr_token,
                chart=chart,
            )
            self._profiles[user_id] = profile
            self._username_index[key] = user_id
            self._qr_index[qr_token] = user_id
            return profile

    def set_premium(self, user_id: UUID, is_premium: bool) -> FriendProfile:
        with self._lock:
            profile = self._require_profile_locked(user_id)
            profile.is_premium = is_premium
            return profile

    def upsert_chart(
        self,
        user_id: UUID,
        chart: ChartIdentitySnapshot | Mapping[str, Any],
    ) -> FriendProfile:
        snap = (
            chart
            if isinstance(chart, ChartIdentitySnapshot)
            else ChartIdentitySnapshot.from_mapping(chart)
        )
        with self._lock:
            profile = self._require_profile_locked(user_id)
            profile.chart = snap
            return profile

    def get_profile(self, user_id: UUID) -> FriendProfile | None:
        with self._lock:
            return self._profiles.get(user_id)

    def qr_payload_for(self, user_id: UUID) -> str:
        with self._lock:
            profile = self._require_profile_locked(user_id)
            return f"{QR_PREFIX}{profile.qr_token}"

    def add_friend(
        self,
        requester_id: UUID,
        *,
        username: str | None = None,
        qr_payload: str | None = None,
    ) -> FriendshipEdge:
        if bool(username) == bool(qr_payload):
            raise FriendshipError(
                "missing_target",
                "Provide exactly one of username or qr_payload",
            )

        with self._lock:
            self._require_profile_locked(requester_id)
            if username:
                target_id = self._username_index.get(_norm_username(username).lower())
                if target_id is None:
                    raise FriendshipError("user_not_found", f"@{username} not found")
                method: AddFriendMethod = "username"
            else:
                assert qr_payload is not None
                token = qr_payload.strip()
                if token.startswith(QR_PREFIX):
                    token = token[len(QR_PREFIX) :]
                target_id = self._qr_index.get(token) or self._username_index.get(
                    token.lower()
                )
                if target_id is None:
                    raise FriendshipError("qr_not_found", "QR invite not found")
                method = "qr"

            if target_id == requester_id:
                raise FriendshipError("cannot_add_self", "Cannot add yourself")

            self._assert_free_capacity_locked(requester_id)

            key = (requester_id, target_id)
            reverse = (target_id, requester_id)
            existing = self._edges.get(key) or self._edges.get(reverse)
            if existing is not None:
                if existing.status == "accepted":
                    raise FriendshipError("already_friends", "Already friends")
                if existing.status == "pending":
                    raise FriendshipError(
                        "already_pending", "Friend request already pending"
                    )

            edge = FriendshipEdge(
                requester_id=requester_id,
                addressee_id=target_id,
                status="pending",
                method=method,
            )
            self._edges[key] = edge
            self._permissions.setdefault(key, ChartSharePermission())
            self._permissions.setdefault(reverse, ChartSharePermission())
            return edge

    def respond_to_request(
        self,
        addressee_id: UUID,
        requester_id: UUID,
        *,
        accept: bool,
    ) -> FriendshipEdge:
        with self._lock:
            key = (requester_id, addressee_id)
            edge = self._edges.get(key)
            if edge is None or edge.status != "pending":
                raise FriendshipError("request_not_found", "Pending request not found")
            if edge.addressee_id != addressee_id:
                raise FriendshipError("forbidden", "Only the addressee can respond")

            if accept:
                self._assert_free_capacity_locked(addressee_id)
                self._assert_free_capacity_locked(requester_id)
                edge.status = "accepted"
                edge.accepted_at = datetime.now(timezone.utc)
            else:
                edge.status = "rejected"
            return edge

    def list_friends(self, user_id: UUID) -> list[dict[str, Any]]:
        with self._lock:
            rows: list[dict[str, Any]] = []
            for edge in self._edges.values():
                if edge.status != "accepted":
                    continue
                if user_id == edge.requester_id:
                    other_id = edge.addressee_id
                elif user_id == edge.addressee_id:
                    other_id = edge.requester_id
                else:
                    continue
                other = self._profiles[other_id]
                perm_out = self._permissions.get(
                    (user_id, other_id), ChartSharePermission()
                )
                perm_in = self._permissions.get(
                    (other_id, user_id), ChartSharePermission()
                )
                rows.append(
                    {
                        "user_id": str(other_id),
                        "username": other.username,
                        "display_name": other.display_name,
                        "status": edge.status,
                        "method": edge.method,
                        "my_permissions": perm_out.to_dict(),
                        "their_permissions": perm_in.to_dict(),
                        "can_compare": perm_out.allows_scoring()
                        and perm_in.allows_scoring(),
                    }
                )
            rows.sort(key=lambda r: r["username"])
            return rows

    def list_pending_incoming(self, user_id: UUID) -> list[dict[str, Any]]:
        with self._lock:
            rows: list[dict[str, Any]] = []
            for edge in self._edges.values():
                if edge.status == "pending" and edge.addressee_id == user_id:
                    other = self._profiles[edge.requester_id]
                    rows.append(
                        {
                            "requester_id": str(edge.requester_id),
                            "username": other.username,
                            "display_name": other.display_name,
                            "method": edge.method,
                        }
                    )
            return rows

    def set_share_permissions(
        self,
        owner_id: UUID,
        friend_id: UUID,
        *,
        share_summary: bool | None = None,
        share_bazi: bool | None = None,
        share_ziwei: bool | None = None,
    ) -> ChartSharePermission:
        with self._lock:
            if not self._are_accepted_locked(owner_id, friend_id):
                raise FriendshipError(
                    "not_friends",
                    "Share permissions require an accepted friendship",
                )
            key = (owner_id, friend_id)
            perm = self._permissions.get(key) or ChartSharePermission()
            if share_summary is not None:
                perm.share_summary = share_summary
            if share_bazi is not None:
                perm.share_bazi = share_bazi
            if share_ziwei is not None:
                perm.share_ziwei = share_ziwei
            self._permissions[key] = perm
            return perm

    def compare(
        self,
        user_id: UUID,
        friend_id: UUID,
        *,
        category: RelationshipCategory = "友情",
    ) -> dict[str, Any]:
        if category not in VALID_CATEGORIES:
            raise FriendshipError(
                "invalid_category",
                "category must be one of 愛情/友情/事業夥伴",
            )
        with self._lock:
            if not self._are_accepted_locked(user_id, friend_id):
                raise FriendshipError("not_friends", "Friendship not accepted")

            me = self._require_profile_locked(user_id)
            them = self._require_profile_locked(friend_id)
            if me.chart is None or them.chart is None:
                raise FriendshipError(
                    "chart_missing",
                    "Both users must publish a chart identity snapshot first",
                )

            perm_out = self._permissions.get(
                (user_id, friend_id), ChartSharePermission()
            )
            perm_in = self._permissions.get(
                (friend_id, user_id), ChartSharePermission()
            )
            if not perm_out.allows_scoring() or not perm_in.allows_scoring():
                raise FriendshipError(
                    "permission_denied",
                    "Mutual chart-share permission required "
                    "(share_summary + share_bazi and/or share_ziwei)",
                )

            if not me.is_premium:
                accepted = self._accepted_friend_ids_locked(user_id)
                if friend_id not in accepted:
                    raise FriendshipError("not_friends", "Friendship not accepted")
                if len(accepted) > FREE_FRIEND_COMPARISON_LIMIT:
                    raise FriendshipError(
                        "free_limit",
                        "Free plan includes 1 friend comparison — upgrade for more",
                    )

            payload = score_dual_compatibility(me.chart, them.chart)
            payload["category"] = category
            payload["category_score"] = int(payload["categories"][category])
            payload["friend"] = {
                "user_id": str(friend_id),
                "username": them.username,
                "display_name": them.display_name,
            }
            payload["permissions"] = {
                "mine": perm_out.to_dict(),
                "theirs": perm_in.to_dict(),
            }
            self._comparisons[_pair_key(user_id, friend_id)] = payload
            return payload

    def _require_profile_locked(self, user_id: UUID) -> FriendProfile:
        profile = self._profiles.get(user_id)
        if profile is None:
            raise FriendshipError(
                "username_required",
                "Claim a username before using 合盤 social features",
            )
        return profile

    def _accepted_friend_ids_locked(self, user_id: UUID) -> set[UUID]:
        out: set[UUID] = set()
        for edge in self._edges.values():
            if edge.status != "accepted":
                continue
            if edge.requester_id == user_id:
                out.add(edge.addressee_id)
            elif edge.addressee_id == user_id:
                out.add(edge.requester_id)
        return out

    def _assert_free_capacity_locked(self, user_id: UUID) -> None:
        profile = self._profiles[user_id]
        if profile.is_premium:
            return
        if len(self._accepted_friend_ids_locked(user_id)) >= FREE_FRIEND_COMPARISON_LIMIT:
            raise FriendshipError(
                "free_limit",
                "Free plan includes 1 friend comparison — upgrade for more",
            )

    def _are_accepted_locked(self, a: UUID, b: UUID) -> bool:
        forward = self._edges.get((a, b))
        reverse = self._edges.get((b, a))
        return (forward is not None and forward.status == "accepted") or (
            reverse is not None and reverse.status == "accepted"
        )


_MEMORY_REPO = MemoryFriendshipRepository()


def get_friendship_repo() -> MemoryFriendshipRepository:
    return _MEMORY_REPO


def reset_friendship_repo() -> None:
    _MEMORY_REPO.clear()


__all__ = [
    "FREE_FRIEND_COMPARISON_LIMIT",
    "QR_PREFIX",
    "VALID_CATEGORIES",
    "ChartSharePermission",
    "FriendshipEdge",
    "FriendshipError",
    "FriendProfile",
    "MemoryFriendshipRepository",
    "get_friendship_repo",
    "reset_friendship_repo",
]
