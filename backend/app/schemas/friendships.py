"""Pydantic schemas for 合盤 friendships API (NS-35 / NS-90)."""

from __future__ import annotations

from typing import Any, Literal
from uuid import UUID

from pydantic import BaseModel, Field, model_validator

CategoryLiteral = Literal["愛情", "友情", "事業夥伴"]
InviteStatusLiteral = Literal["pending", "accepted", "expired", "revoked"]


class ChartIdentityBody(BaseModel):
    """Dual-chart identity for 合盤 scoring (NS-35 + NS-36)."""

    day_master_stem: str | None = Field(default=None, description="日干, e.g. 壬")
    day_master_element: str | None = Field(default=None, description="日主五行, e.g. 水")
    ming_gong_stars: list[str] = Field(
        default_factory=list,
        description="命宮主星 list, e.g. [紫微, 天府]",
    )
    # NS-36 optional detail — unlocks 干支合沖刑害 / 夫妻宮 / 四化互飛.
    stems: list[str] = Field(
        default_factory=list,
        description="四柱天干 list, e.g. [甲, 丙, 壬, 庚]",
    )
    branches: list[str] = Field(
        default_factory=list,
        description="四柱地支 list, e.g. [子, 寅, 午, 戌]",
    )
    pillars: list[str] = Field(
        default_factory=list,
        description="Optional 四柱 labels, e.g. [甲子, 丙寅, 壬午, 庚戌]",
    )
    spouse_palace_stars: list[str] = Field(
        default_factory=list,
        description="夫妻宮主星 list",
    )
    year_stem: str | None = Field(
        default=None,
        description="生年天干 for 四化互飛, e.g. 甲",
    )
    sihua: dict[str, str] | None = Field(
        default=None,
        description="Optional precomputed 四化 map, e.g. {化祿: 廉貞}",
    )


class ClaimUsernameRequest(BaseModel):
    username: str = Field(..., min_length=3, max_length=24)
    display_name: str | None = None


class ClaimUsernameResponse(BaseModel):
    username: str
    display_name: str | None = None
    qr_payload: str
    is_premium: bool = False


class UpsertChartRequest(BaseModel):
    chart: ChartIdentityBody


class AddFriendRequest(BaseModel):
    username: str | None = None
    qr_payload: str | None = None

    @model_validator(mode="after")
    def exactly_one_target(self) -> AddFriendRequest:
        has_user = bool(self.username and self.username.strip())
        has_qr = bool(self.qr_payload and self.qr_payload.strip())
        if has_user == has_qr:
            raise ValueError("Provide exactly one of username or qr_payload")
        return self


class FriendshipEdgeResponse(BaseModel):
    requester_id: UUID
    addressee_id: UUID
    status: str
    method: str


VisibilityScopeLiteral = Literal["summary", "pending_full", "mutual_full"]


class FriendListItem(BaseModel):
    user_id: UUID
    username: str
    display_name: str | None = None
    status: str
    method: str
    my_permissions: dict[str, bool]
    their_permissions: dict[str, bool]
    can_compare: bool
    # NS-119 — mutual visibility scope for full 命盤 peek.
    visibility_scope: VisibilityScopeLiteral = "summary"
    my_full_chart_opt_in: bool = False
    their_full_chart_opt_in: bool = False
    can_view_full_chart: bool = False


class PendingRequestItem(BaseModel):
    requester_id: UUID
    username: str
    display_name: str | None = None
    method: str


class RespondFriendRequest(BaseModel):
    requester_id: UUID
    accept: bool = True


class SharePermissionsRequest(BaseModel):
    friend_id: UUID
    share_summary: bool | None = None
    share_bazi: bool | None = None
    share_ziwei: bool | None = None
    full_chart_opt_in: bool | None = None


class SharePermissionsResponse(BaseModel):
    friend_id: UUID
    permissions: dict[str, bool]


class FriendChartPeekResponse(BaseModel):
    """Mutual-consent read-only 命盤 peek (NS-119) — never raw birth fields."""

    friend_id: UUID
    username: str
    display_name: str | None = None
    consent_chrome_zh: str = "雙方同意可見"
    scope: VisibilityScopeLiteral = "mutual_full"
    chart: dict[str, Any]


class CompareRequest(BaseModel):
    friend_id: UUID
    category: CategoryLiteral = "友情"


class CompareResponse(BaseModel):
    overall_score: int
    bazi_score: int
    ziwei_score: int
    category: CategoryLiteral
    category_score: int
    categories: dict[str, int]
    category_labels: list[str]
    summary_zh: str
    bazi: dict[str, Any]
    ziwei: dict[str, Any]
    friend: dict[str, Any]
    permissions: dict[str, Any]


class HepanInviteResponse(BaseModel):
    """Opaque invite — never includes birth date/time/place/chart JSON (NS-90)."""

    token: str
    deep_link: str
    status: InviteStatusLiteral
    created_at: str
    expires_at: str
    inviter_id: UUID
    accepted_by: UUID | None = None
    inviter_username: str | None = None
    inviter_display_name: str | None = None
    message_zh: str | None = None


class AcceptInviteRequest(BaseModel):
    token: str | None = None
    deep_link: str | None = None

    @model_validator(mode="after")
    def exactly_one_token(self) -> AcceptInviteRequest:
        has_token = bool(self.token and self.token.strip())
        has_link = bool(self.deep_link and self.deep_link.strip())
        if has_token == has_link:
            raise ValueError("Provide exactly one of token or deep_link")
        return self


class ResendInviteRequest(BaseModel):
    token: str


class ContactsSyncRequest(BaseModel):
    opt_in: bool = False


class ContactsSyncResponse(BaseModel):
    opt_in: bool
    auto_send_invites: bool = False


class FriendsBundleResponse(BaseModel):
    me: ClaimUsernameResponse | None = None
    friends: list[FriendListItem]
    pending_incoming: list[PendingRequestItem]
    pending_outgoing_invites: list[HepanInviteResponse] = Field(default_factory=list)
    free_friend_limit: int
    is_premium: bool = False
    contacts_sync: ContactsSyncResponse = Field(
        default_factory=lambda: ContactsSyncResponse(opt_in=False, auto_send_invites=False)
    )
