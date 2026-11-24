"""In-memory friendships + chart-share permissions for 合盤 (NS-35 / NS-90).

MVP scope
---------
- Claim a unique username and mint a QR invite payload
- Add friend by username or QR (contacts optional / out of band)
- Free tier: at most **one** accepted friend comparison
- Mutual chart-share permission gates before dual scoring
- Dual score via :mod:`app.services.compatibility_score` (八字 + 紫微)

NS-90 — consent-first invite
----------------------------
- Opaque invite tokens (QR / deep link) carry **no** birth/chart payload
- Invitee must accept before any 八字/紫微 compatibility is computed
- Pending invites expire ≤7 days; quiet resend after expire
- Revoke / remove clears shared chart access for both sides
- Contacts sync is opt-in and never auto-sends invites
"""

from __future__ import annotations

import re
import secrets
import threading
from dataclasses import dataclass, field
from datetime import datetime, timedelta, timezone
from typing import Any, Literal, Mapping
from uuid import UUID

from app.services.compatibility_score import (
    ChartIdentitySnapshot,
    score_dual_compatibility,
)

FREE_FRIEND_COMPARISON_LIMIT = 1
QR_PREFIX = "northstar://friend/"
# NS-90 — shareable invite deep link (opaque token only; never embeds birth data).
INVITE_PREFIX = "northstar://hepan/invite/"
INVITE_TTL_DAYS = 7
_USERNAME_RE = re.compile(r"^[A-Za-z0-9_]{3,24}$")

# Birth / chart keys that must never appear in invite link payloads.
BIRTH_PAYLOAD_BANLIST: frozenset[str] = frozenset(
    {
        "birth_date",
        "birth_time",
        "birth_place",
        "birthDate",
        "birthTime",
        "birthPlace",
        "lat",
        "lng",
        "latitude",
        "longitude",
        "chart_json",
        "chartJson",
        "day_master",
        "dayMaster",
        "pillars",
        "stems",
        "branches",
    }
)

FriendshipStatus = Literal["pending", "accepted", "rejected"]
InviteStatus = Literal["pending", "accepted", "expired", "revoked"]
AddFriendMethod = Literal["username", "qr", "invite"]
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
    """What chart slices a user opts to share with a specific friend.

    NS-119 — mutual visibility scope
    --------------------------------
    - ``share_summary`` defaults True: 合盤摘要 (dual weather / agency) after accept
    - ``full_chart_opt_in`` defaults False: interactive 命盤 peek needs **mutual** opt-in
    - Legacy ``share_bazi`` / ``share_ziwei`` remain for older clients; scoring no longer
      requires them (summary identity snapshot is enough for free 1-friend compare)
    """

    share_summary: bool = True
    share_bazi: bool = False
    share_ziwei: bool = False
    full_chart_opt_in: bool = False

    def allows_scoring(self) -> bool:
        """Summary scope is enough for dual 合盤 weather / compare (NS-119)."""
        return self.share_summary

    def allows_full_chart(self) -> bool:
        """Owner-side intent to share interactive 命盤 (still needs mutual)."""
        return self.full_chart_opt_in

    def to_dict(self) -> dict[str, bool]:
        return {
            "share_summary": self.share_summary,
            "share_bazi": self.share_bazi,
            "share_ziwei": self.share_ziwei,
            "full_chart_opt_in": self.full_chart_opt_in,
        }


def visibility_scope_for(
    mine: ChartSharePermission, theirs: ChartSharePermission
) -> str:
    """Resolve mutual visibility: ``summary`` | ``pending_full`` | ``mutual_full``."""
    if mine.full_chart_opt_in and theirs.full_chart_opt_in:
        return "mutual_full"
    if mine.full_chart_opt_in or theirs.full_chart_opt_in:
        return "pending_full"
    return "summary"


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


@dataclass
class HepanInvite:
    """Opaque 合盤 invite (NS-90) — token never embeds birth/chart data."""

    token: str
    inviter_id: UUID
    status: InviteStatus = "pending"
    created_at: datetime = field(default_factory=lambda: datetime.now(timezone.utc))
    expires_at: datetime = field(
        default_factory=lambda: datetime.now(timezone.utc)
        + timedelta(days=INVITE_TTL_DAYS)
    )
    accepted_by: UUID | None = None
    accepted_at: datetime | None = None

    def deep_link(self) -> str:
        return f"{INVITE_PREFIX}{self.token}"

    def to_public_dict(self, *, now: datetime | None = None) -> dict[str, Any]:
        """Serialize for API — excludes any birth/chart fields by construction."""
        clock = now or datetime.now(timezone.utc)
        status = self.status
        if status == "pending" and clock >= self.expires_at:
            status = "expired"
        payload = {
            "token": self.token,
            "deep_link": self.deep_link(),
            "status": status,
            "created_at": self.created_at.isoformat(),
            "expires_at": self.expires_at.isoformat(),
            "inviter_id": str(self.inviter_id),
            "accepted_by": str(self.accepted_by) if self.accepted_by else None,
        }
        # Hard guard: never leak banned keys even if a future edit adds them.
        for banned in BIRTH_PAYLOAD_BANLIST:
            payload.pop(banned, None)
        return payload


@dataclass
class ContactsSyncPreference:
    """Contacts sync is opt-in and never auto-sends invites (NS-90)."""

    opt_in: bool = False
    auto_send_invites: bool = False  # always False — never flipped on


def _norm_username(raw: str) -> str:
    return raw.strip().lstrip("@")


def _pair_key(a: UUID, b: UUID) -> tuple[UUID, UUID]:
    return (a, b) if str(a) < str(b) else (b, a)


def _utc_now() -> datetime:
    return datetime.now(timezone.utc)


class MemoryFriendshipRepository:
    """Thread-safe in-memory store for NS-35 / NS-90 API + tests."""

    def __init__(self) -> None:
        self._lock = threading.Lock()
        self._profiles: dict[UUID, FriendProfile] = {}
        self._username_index: dict[str, UUID] = {}
        self._qr_index: dict[str, UUID] = {}
        self._edges: dict[tuple[UUID, UUID], FriendshipEdge] = {}
        self._permissions: dict[tuple[UUID, UUID], ChartSharePermission] = {}
        self._comparisons: dict[tuple[UUID, UUID], dict[str, Any]] = {}
        self._invites: dict[str, HepanInvite] = {}
        self._contacts: dict[UUID, ContactsSyncPreference] = {}

    def clear(self) -> None:
        with self._lock:
            self._profiles.clear()
            self._username_index.clear()
            self._qr_index.clear()
            self._edges.clear()
            self._permissions.clear()
            self._comparisons.clear()
            self._invites.clear()
            self._contacts.clear()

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
                scope = visibility_scope_for(perm_out, perm_in)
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
                        "visibility_scope": scope,
                        "my_full_chart_opt_in": perm_out.full_chart_opt_in,
                        "their_full_chart_opt_in": perm_in.full_chart_opt_in,
                        "can_view_full_chart": scope == "mutual_full",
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
        full_chart_opt_in: bool | None = None,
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
            if full_chart_opt_in is not None:
                perm.full_chart_opt_in = full_chart_opt_in
            self._permissions[key] = perm
            return perm

    def friend_chart_peek(
        self, viewer_id: UUID, friend_id: UUID
    ) -> dict[str, Any]:
        """Read-only friend 命盤 peek — requires mutual full-chart opt-in (NS-119).

        Never returns raw birth time / place strings (even when mutual).
        """
        with self._lock:
            if not self._are_accepted_locked(viewer_id, friend_id):
                raise FriendshipError("not_friends", "Friendship not accepted")
            mine = self._permissions.get(
                (viewer_id, friend_id), ChartSharePermission()
            )
            theirs = self._permissions.get(
                (friend_id, viewer_id), ChartSharePermission()
            )
            if visibility_scope_for(mine, theirs) != "mutual_full":
                raise FriendshipError(
                    "full_chart_locked",
                    "Mutual 「互相可見命盤」 opt-in required before chart peek",
                )
            them = self._require_profile_locked(friend_id)
            chart = them.chart
            if chart is None:
                raise FriendshipError(
                    "chart_missing",
                    "Friend has not published a chart identity snapshot yet",
                )
            # Structured identity / pillars only — strip any birth field leakage.
            payload: dict[str, Any] = {
                "friend_id": str(friend_id),
                "username": them.username,
                "display_name": them.display_name,
                "consent_chrome_zh": "雙方同意可見",
                "scope": "mutual_full",
                "chart": {
                    "day_master_stem": chart.day_master_stem,
                    "day_master_element": chart.day_master_element,
                    "ming_gong_stars": list(chart.ming_gong_stars),
                    "stems": list(chart.stems),
                    "branches": list(chart.branches),
                    "spouse_palace_stars": list(chart.spouse_palace_stars),
                },
            }
            for banned in BIRTH_PAYLOAD_BANLIST:
                payload.pop(banned, None)
                payload["chart"].pop(banned, None)
            return payload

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
                    "Mutual summary share required (share_summary) for 合盤 compare",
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

    # --- NS-90 consent-first invite ---------------------------------------

    def create_invite(self, inviter_id: UUID) -> HepanInvite:
        """Mint an opaque invite deep link (no birth/chart fields)."""
        with self._lock:
            self._require_profile_locked(inviter_id)
            self._expire_stale_locked()
            # Free tier still limited to 1 accepted friend; creating an invite
            # while at capacity is blocked so we never pressure dark-pattern spam.
            self._assert_free_capacity_locked(inviter_id)
            token = secrets.token_urlsafe(18)
            invite = HepanInvite(
                token=token,
                inviter_id=inviter_id,
                expires_at=_utc_now() + timedelta(days=INVITE_TTL_DAYS),
            )
            self._invites[token] = invite
            return invite

    def peek_invite(self, token_or_link: str) -> dict[str, Any]:
        """Public peek — status + inviter display only; never chart JSON."""
        token = self._normalize_invite_token(token_or_link)
        with self._lock:
            self._expire_stale_locked()
            invite = self._invites.get(token)
            if invite is None:
                raise FriendshipError("invite_not_found", "Invite not found")
            inviter = self._profiles.get(invite.inviter_id)
            public = invite.to_public_dict()
            public["inviter_username"] = inviter.username if inviter else None
            public["inviter_display_name"] = (
                inviter.display_name if inviter else None
            )
            # Quiet expired copy for clients — no guilt nudge.
            if public["status"] == "expired":
                public["message_zh"] = "邀請已過期，可請對方重新發送。"
            elif public["status"] == "pending":
                public["message_zh"] = "對方接受後，才會一起看合盤節奏。"
            return public

    def accept_invite(self, invitee_id: UUID, token_or_link: str) -> FriendshipEdge:
        """Invitee consent — only then may dual scores be computed."""
        token = self._normalize_invite_token(token_or_link)
        with self._lock:
            self._expire_stale_locked()
            invite = self._invites.get(token)
            if invite is None:
                raise FriendshipError("invite_not_found", "Invite not found")
            if invite.status == "expired" or _utc_now() >= invite.expires_at:
                invite.status = "expired"
                raise FriendshipError("invite_expired", "Invite has expired")
            if invite.status == "revoked":
                raise FriendshipError("invite_revoked", "Invite was revoked")
            if invite.status == "accepted":
                raise FriendshipError("invite_already_accepted", "Invite already used")
            if invite.inviter_id == invitee_id:
                raise FriendshipError("cannot_add_self", "Cannot accept your own invite")

            self._require_profile_locked(invitee_id)
            self._require_profile_locked(invite.inviter_id)
            self._assert_free_capacity_locked(invitee_id)
            self._assert_free_capacity_locked(invite.inviter_id)

            key = (invite.inviter_id, invitee_id)
            reverse = (invitee_id, invite.inviter_id)
            existing = self._edges.get(key) or self._edges.get(reverse)
            if existing is not None and existing.status == "accepted":
                raise FriendshipError("already_friends", "Already friends")

            edge = FriendshipEdge(
                requester_id=invite.inviter_id,
                addressee_id=invitee_id,
                status="accepted",
                method="invite",
                accepted_at=_utc_now(),
            )
            # Prefer inviter→invitee direction as the canonical edge.
            if reverse in self._edges:
                del self._edges[reverse]
            self._edges[key] = edge
            self._permissions.setdefault(key, ChartSharePermission())
            self._permissions.setdefault(reverse, ChartSharePermission())

            invite.status = "accepted"
            invite.accepted_by = invitee_id
            invite.accepted_at = _utc_now()
            return edge

    def resend_invite(self, inviter_id: UUID, token_or_link: str) -> HepanInvite:
        """Quietly mint a fresh invite after expire — no dark-pattern pressure."""
        token = self._normalize_invite_token(token_or_link)
        with self._lock:
            self._expire_stale_locked()
            old = self._invites.get(token)
            if old is None or old.inviter_id != inviter_id:
                raise FriendshipError("invite_not_found", "Invite not found")
            if old.status == "accepted":
                raise FriendshipError(
                    "invite_already_accepted",
                    "Accepted invites cannot be resent",
                )
            if old.status == "pending" and _utc_now() < old.expires_at:
                raise FriendshipError(
                    "invite_still_active",
                    "Invite is still pending — share the existing link",
                )
            old.status = "expired"
            # create_invite needs the lock; inline mint while held.
            self._assert_free_capacity_locked(inviter_id)
            new_token = secrets.token_urlsafe(18)
            invite = HepanInvite(
                token=new_token,
                inviter_id=inviter_id,
                expires_at=_utc_now() + timedelta(days=INVITE_TTL_DAYS),
            )
            self._invites[new_token] = invite
            return invite

    def list_pending_outgoing_invites(self, user_id: UUID) -> list[dict[str, Any]]:
        with self._lock:
            self._expire_stale_locked()
            rows: list[dict[str, Any]] = []
            for invite in self._invites.values():
                if invite.inviter_id != user_id:
                    continue
                if invite.status not in ("pending", "expired"):
                    continue
                rows.append(invite.to_public_dict())
            rows.sort(key=lambda r: r["created_at"], reverse=True)
            return rows

    def revoke_friend(self, user_id: UUID, friend_id: UUID) -> None:
        """Remove friendship and clear shared chart access / cached scores."""
        with self._lock:
            key = (user_id, friend_id)
            reverse = (friend_id, user_id)
            edge = self._edges.get(key) or self._edges.get(reverse)
            if edge is None:
                raise FriendshipError("not_friends", "Friendship not found")
            self._edges.pop(key, None)
            self._edges.pop(reverse, None)
            self._permissions.pop(key, None)
            self._permissions.pop(reverse, None)
            self._comparisons.pop(_pair_key(user_id, friend_id), None)
            # Revoke any still-pending invites between the pair.
            for invite in self._invites.values():
                if invite.status != "pending":
                    continue
                if invite.inviter_id == user_id and invite.accepted_by is None:
                    # Only revoke invites owned by the acting user that target
                    # this relationship path; open invites stay unless owned.
                    pass
            for invite in list(self._invites.values()):
                if (
                    invite.inviter_id == user_id
                    and invite.status == "pending"
                ):
                    # Keep open invites to *other* people; revoke only if this
                    # invite was already accepted by friend_id.
                    continue
                if (
                    invite.accepted_by == friend_id
                    and invite.inviter_id == user_id
                    and invite.status == "accepted"
                ):
                    invite.status = "revoked"

    def get_contacts_preference(self, user_id: UUID) -> ContactsSyncPreference:
        with self._lock:
            return self._contacts.get(user_id) or ContactsSyncPreference()

    def set_contacts_opt_in(self, user_id: UUID, *, opt_in: bool) -> ContactsSyncPreference:
        """Opt-in only — ``auto_send_invites`` is always forced False."""
        with self._lock:
            pref = ContactsSyncPreference(opt_in=opt_in, auto_send_invites=False)
            self._contacts[user_id] = pref
            return pref

    def get_cached_comparison(
        self, user_id: UUID, friend_id: UUID
    ) -> dict[str, Any] | None:
        with self._lock:
            if not self._are_accepted_locked(user_id, friend_id):
                return None
            return self._comparisons.get(_pair_key(user_id, friend_id))

    @staticmethod
    def _normalize_invite_token(token_or_link: str) -> str:
        raw = token_or_link.strip()
        if raw.startswith(INVITE_PREFIX):
            return raw[len(INVITE_PREFIX) :]
        return raw

    def _expire_stale_locked(self) -> None:
        now = _utc_now()
        for invite in self._invites.values():
            if invite.status == "pending" and now >= invite.expires_at:
                invite.status = "expired"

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
    "BIRTH_PAYLOAD_BANLIST",
    "ContactsSyncPreference",
    "FREE_FRIEND_COMPARISON_LIMIT",
    "HepanInvite",
    "INVITE_PREFIX",
    "INVITE_TTL_DAYS",
    "QR_PREFIX",
    "VALID_CATEGORIES",
    "ChartSharePermission",
    "FriendshipEdge",
    "FriendshipError",
    "FriendProfile",
    "MemoryFriendshipRepository",
    "get_friendship_repo",
    "reset_friendship_repo",
    "visibility_scope_for",
]
