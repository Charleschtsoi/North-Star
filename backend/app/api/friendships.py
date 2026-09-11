"""合盤 friendships HTTP API — add friend + dual compatibility (NS-35)."""

from __future__ import annotations

from typing import Annotated
from uuid import UUID

from fastapi import APIRouter, Depends, HTTPException, status

from app.auth.deps import require_user
from app.auth.service import AuthUser
from app.schemas.friendships import (
    AddFriendRequest,
    ClaimUsernameRequest,
    ClaimUsernameResponse,
    CompareRequest,
    CompareResponse,
    FriendListItem,
    FriendshipEdgeResponse,
    FriendsBundleResponse,
    PendingRequestItem,
    RespondFriendRequest,
    SharePermissionsRequest,
    SharePermissionsResponse,
    UpsertChartRequest,
)
from app.services.friendships import (
    FREE_FRIEND_COMPARISON_LIMIT,
    FriendshipError,
    MemoryFriendshipRepository,
    get_friendship_repo,
)

router = APIRouter(prefix="/friends", tags=["friends"])

_ERROR_STATUS: dict[str, int] = {
    "invalid_username": status.HTTP_422_UNPROCESSABLE_ENTITY,
    "username_taken": status.HTTP_409_CONFLICT,
    "username_required": status.HTTP_400_BAD_REQUEST,
    "missing_target": status.HTTP_422_UNPROCESSABLE_ENTITY,
    "user_not_found": status.HTTP_404_NOT_FOUND,
    "qr_not_found": status.HTTP_404_NOT_FOUND,
    "cannot_add_self": status.HTTP_400_BAD_REQUEST,
    "already_friends": status.HTTP_409_CONFLICT,
    "already_pending": status.HTTP_409_CONFLICT,
    "request_not_found": status.HTTP_404_NOT_FOUND,
    "forbidden": status.HTTP_403_FORBIDDEN,
    "not_friends": status.HTTP_403_FORBIDDEN,
    "permission_denied": status.HTTP_403_FORBIDDEN,
    "chart_missing": status.HTTP_400_BAD_REQUEST,
    "free_limit": status.HTTP_402_PAYMENT_REQUIRED,
    "invalid_category": status.HTTP_422_UNPROCESSABLE_ENTITY,
}


def _raise(exc: FriendshipError) -> None:
    raise HTTPException(
        status_code=_ERROR_STATUS.get(exc.code, status.HTTP_400_BAD_REQUEST),
        detail={"code": exc.code, "message": exc.message},
    ) from exc


def _profile_response(
    repo: MemoryFriendshipRepository, user_id: UUID
) -> ClaimUsernameResponse | None:
    profile = repo.get_profile(user_id)
    if profile is None:
        return None
    return ClaimUsernameResponse(
        username=profile.username,
        display_name=profile.display_name,
        qr_payload=repo.qr_payload_for(user_id),
        is_premium=profile.is_premium,
    )


@router.post(
    "/username",
    response_model=ClaimUsernameResponse,
    summary="Claim username + mint QR invite payload",
)
def claim_username(
    body: ClaimUsernameRequest,
    user: Annotated[AuthUser, Depends(require_user)],
    repo: Annotated[MemoryFriendshipRepository, Depends(get_friendship_repo)],
) -> ClaimUsernameResponse:
    try:
        profile = repo.claim_username(
            user.id,
            body.username,
            display_name=body.display_name or user.display_name,
        )
        return ClaimUsernameResponse(
            username=profile.username,
            display_name=profile.display_name,
            qr_payload=repo.qr_payload_for(user.id),
            is_premium=profile.is_premium,
        )
    except FriendshipError as exc:
        _raise(exc)
        raise  # pragma: no cover


@router.put(
    "/chart",
    response_model=ClaimUsernameResponse,
    summary="Publish chart identity snapshot used for 合盤 scoring",
)
def upsert_chart(
    body: UpsertChartRequest,
    user: Annotated[AuthUser, Depends(require_user)],
    repo: Annotated[MemoryFriendshipRepository, Depends(get_friendship_repo)],
) -> ClaimUsernameResponse:
    try:
        repo.upsert_chart(user.id, body.chart.model_dump(exclude_none=True))
        me = _profile_response(repo, user.id)
        assert me is not None
        return me
    except FriendshipError as exc:
        _raise(exc)
        raise  # pragma: no cover


@router.get(
    "",
    response_model=FriendsBundleResponse,
    summary="List friends, pending invites, and my QR payload",
)
def list_friends_bundle(
    user: Annotated[AuthUser, Depends(require_user)],
    repo: Annotated[MemoryFriendshipRepository, Depends(get_friendship_repo)],
) -> FriendsBundleResponse:
    me = _profile_response(repo, user.id)
    friends = [
        FriendListItem(
            user_id=UUID(row["user_id"]),
            username=row["username"],
            display_name=row["display_name"],
            status=row["status"],
            method=row["method"],
            my_permissions=row["my_permissions"],
            their_permissions=row["their_permissions"],
            can_compare=row["can_compare"],
        )
        for row in (repo.list_friends(user.id) if me else [])
    ]
    pending = [
        PendingRequestItem(
            requester_id=UUID(row["requester_id"]),
            username=row["username"],
            display_name=row["display_name"],
            method=row["method"],
        )
        for row in (repo.list_pending_incoming(user.id) if me else [])
    ]
    return FriendsBundleResponse(
        me=me,
        friends=friends,
        pending_incoming=pending,
        free_friend_limit=FREE_FRIEND_COMPARISON_LIMIT,
        is_premium=bool(me and me.is_premium),
    )


@router.post(
    "/add",
    response_model=FriendshipEdgeResponse,
    summary="Add friend via username or QR payload",
)
def add_friend(
    body: AddFriendRequest,
    user: Annotated[AuthUser, Depends(require_user)],
    repo: Annotated[MemoryFriendshipRepository, Depends(get_friendship_repo)],
) -> FriendshipEdgeResponse:
    try:
        edge = repo.add_friend(
            user.id,
            username=body.username,
            qr_payload=body.qr_payload,
        )
        return FriendshipEdgeResponse(
            requester_id=edge.requester_id,
            addressee_id=edge.addressee_id,
            status=edge.status,
            method=edge.method,
        )
    except FriendshipError as exc:
        _raise(exc)
        raise  # pragma: no cover


@router.post(
    "/respond",
    response_model=FriendshipEdgeResponse,
    summary="Accept or reject an incoming friend request",
)
def respond_friend(
    body: RespondFriendRequest,
    user: Annotated[AuthUser, Depends(require_user)],
    repo: Annotated[MemoryFriendshipRepository, Depends(get_friendship_repo)],
) -> FriendshipEdgeResponse:
    try:
        edge = repo.respond_to_request(
            user.id, body.requester_id, accept=body.accept
        )
        return FriendshipEdgeResponse(
            requester_id=edge.requester_id,
            addressee_id=edge.addressee_id,
            status=edge.status,
            method=edge.method,
        )
    except FriendshipError as exc:
        _raise(exc)
        raise  # pragma: no cover


@router.patch(
    "/permissions",
    response_model=SharePermissionsResponse,
    summary="Update chart-share permission toward a friend",
)
def patch_permissions(
    body: SharePermissionsRequest,
    user: Annotated[AuthUser, Depends(require_user)],
    repo: Annotated[MemoryFriendshipRepository, Depends(get_friendship_repo)],
) -> SharePermissionsResponse:
    try:
        perm = repo.set_share_permissions(
            user.id,
            body.friend_id,
            share_summary=body.share_summary,
            share_bazi=body.share_bazi,
            share_ziwei=body.share_ziwei,
        )
        return SharePermissionsResponse(
            friend_id=body.friend_id, permissions=perm.to_dict()
        )
    except FriendshipError as exc:
        _raise(exc)
        raise  # pragma: no cover


@router.post(
    "/compare",
    response_model=CompareResponse,
    summary="Dual 合盤 score (八字 + 紫微) for a friend",
)
def compare_friend(
    body: CompareRequest,
    user: Annotated[AuthUser, Depends(require_user)],
    repo: Annotated[MemoryFriendshipRepository, Depends(get_friendship_repo)],
) -> CompareResponse:
    try:
        payload = repo.compare(user.id, body.friend_id, category=body.category)
        return CompareResponse(**payload)
    except FriendshipError as exc:
        _raise(exc)
        raise  # pragma: no cover
