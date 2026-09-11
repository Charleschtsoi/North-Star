"""Pydantic schemas for 合盤 friendships API (NS-35)."""

from __future__ import annotations

from typing import Any, Literal
from uuid import UUID

from pydantic import BaseModel, Field, model_validator

CategoryLiteral = Literal["愛情", "友情", "事業夥伴"]


class ChartIdentityBody(BaseModel):
    """Lightweight dual-chart identity used for MVP scoring."""

    day_master_stem: str | None = Field(default=None, description="日干, e.g. 壬")
    day_master_element: str | None = Field(default=None, description="日主五行, e.g. 水")
    ming_gong_stars: list[str] = Field(
        default_factory=list,
        description="命宮主星 list, e.g. [紫微, 天府]",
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


class FriendListItem(BaseModel):
    user_id: UUID
    username: str
    display_name: str | None = None
    status: str
    method: str
    my_permissions: dict[str, bool]
    their_permissions: dict[str, bool]
    can_compare: bool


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


class SharePermissionsResponse(BaseModel):
    friend_id: UUID
    permissions: dict[str, bool]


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


class FriendsBundleResponse(BaseModel):
    me: ClaimUsernameResponse | None = None
    friends: list[FriendListItem]
    pending_incoming: list[PendingRequestItem]
    free_friend_limit: int
    is_premium: bool = False
