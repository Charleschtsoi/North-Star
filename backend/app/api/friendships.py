"""合盤 friendships HTTP API — add friend + dual compatibility (NS-35 / NS-90)."""

from __future__ import annotations

from typing import Annotated, Any
from uuid import UUID

from fastapi import APIRouter, Depends, HTTPException, Response, status

from app.auth.deps import require_user
from app.auth.service import AuthUser
from app.schemas.friendships import (
    AcceptInviteRequest,
    AddFriendRequest,
    ClaimUsernameRequest,
    ClaimUsernameResponse,
    CompareRequest,
    CompareResponse,
    ContactsSyncRequest,
    ContactsSyncResponse,
    FriendChartPeekResponse,
    FriendListItem,
    FriendshipEdgeResponse,
    FriendsBundleResponse,
    HepanInviteResponse,
    PendingRequestItem,
    ResendInviteRequest,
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
    "full_chart_locked": status.HTTP_403_FORBIDDEN,
    "chart_missing": status.HTTP_400_BAD_REQUEST,
    "free_limit": status.HTTP_402_PAYMENT_REQUIRED,
    "invalid_category": status.HTTP_422_UNPROCESSABLE_ENTITY,
    "invite_not_found": status.HTTP_404_NOT_FOUND,
    "invite_expired": status.HTTP_410_GONE,
    "invite_revoked": status.HTTP_410_GONE,
    "invite_already_accepted": status.HTTP_409_CONFLICT,
    "invite_still_active": status.HTTP_409_CONFLICT,
}


def _invite_response(row: dict[str, Any]) -> HepanInviteResponse:
    return HepanInviteResponse(
        token=row["token"],
        deep_link=row["deep_link"],
        status=row["status"],
        created_at=row["created_at"],
        expires_at=row["expires_at"],
        inviter_id=UUID(row["inviter_id"]),
        accepted_by=UUID(row["accepted_by"]) if row.get("accepted_by") else None,
        inviter_username=row.get("inviter_username"),
        inviter_display_name=row.get("inviter_display_name"),
        message_zh=row.get("message_zh"),
    )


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
            visibility_scope=row.get("visibility_scope", "summary"),
            my_full_chart_opt_in=bool(row.get("my_full_chart_opt_in", False)),
            their_full_chart_opt_in=bool(row.get("their_full_chart_opt_in", False)),
            can_view_full_chart=bool(row.get("can_view_full_chart", False)),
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
    outgoing = [
        _invite_response(row)
        for row in (repo.list_pending_outgoing_invites(user.id) if me else [])
    ]
    contacts = repo.get_contacts_preference(user.id)
    return FriendsBundleResponse(
        me=me,
        friends=friends,
        pending_incoming=pending,
        pending_outgoing_invites=outgoing,
        free_friend_limit=FREE_FRIEND_COMPARISON_LIMIT,
        is_premium=bool(me and me.is_premium),
        contacts_sync=ContactsSyncResponse(
            opt_in=contacts.opt_in,
            auto_send_invites=False,
        ),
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
            full_chart_opt_in=body.full_chart_opt_in,
        )
        return SharePermissionsResponse(
            friend_id=body.friend_id, permissions=perm.to_dict()
        )
    except FriendshipError as exc:
        _raise(exc)
        raise  # pragma: no cover


@router.get(
    "/{friend_id}/chart-peek",
    response_model=FriendChartPeekResponse,
    summary="Mutual-consent read-only 命盤 peek (NS-119)",
)
def peek_friend_chart(
    friend_id: UUID,
    user: Annotated[AuthUser, Depends(require_user)],
    repo: Annotated[MemoryFriendshipRepository, Depends(get_friendship_repo)],
) -> FriendChartPeekResponse:
    try:
        payload = repo.friend_chart_peek(user.id, friend_id)
        return FriendChartPeekResponse(
            friend_id=UUID(payload["friend_id"]),
            username=payload["username"],
            display_name=payload.get("display_name"),
            consent_chrome_zh=payload.get("consent_chrome_zh", "雙方同意可見"),
            scope=payload.get("scope", "mutual_full"),
            chart=payload["chart"],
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


# --- NS-90 consent-first invite -------------------------------------------


@router.post(
    "/invites",
    response_model=HepanInviteResponse,
    summary="Mint opaque 合盤 invite (QR / share link; no birth payload)",
)
def create_hepan_invite(
    user: Annotated[AuthUser, Depends(require_user)],
    repo: Annotated[MemoryFriendshipRepository, Depends(get_friendship_repo)],
) -> HepanInviteResponse:
    try:
        invite = repo.create_invite(user.id)
        return _invite_response(invite.to_public_dict())
    except FriendshipError as exc:
        _raise(exc)
        raise  # pragma: no cover


@router.get(
    "/invites/{token}",
    response_model=HepanInviteResponse,
    summary="Peek invite status (no chart / birth data)",
)
def peek_hepan_invite(
    token: str,
    user: Annotated[AuthUser, Depends(require_user)],
    repo: Annotated[MemoryFriendshipRepository, Depends(get_friendship_repo)],
) -> HepanInviteResponse:
    try:
        return _invite_response(repo.peek_invite(token))
    except FriendshipError as exc:
        _raise(exc)
        raise  # pragma: no cover


@router.post(
    "/invites/accept",
    response_model=FriendshipEdgeResponse,
    summary="Invitee accepts 合盤 invite (consent before scoring)",
)
def accept_hepan_invite(
    body: AcceptInviteRequest,
    user: Annotated[AuthUser, Depends(require_user)],
    repo: Annotated[MemoryFriendshipRepository, Depends(get_friendship_repo)],
) -> FriendshipEdgeResponse:
    try:
        raw = (body.token or body.deep_link or "").strip()
        edge = repo.accept_invite(user.id, raw)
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
    "/invites/resend",
    response_model=HepanInviteResponse,
    summary="Resend after expire (quiet; no dark-pattern pressure)",
)
def resend_hepan_invite(
    body: ResendInviteRequest,
    user: Annotated[AuthUser, Depends(require_user)],
    repo: Annotated[MemoryFriendshipRepository, Depends(get_friendship_repo)],
) -> HepanInviteResponse:
    try:
        invite = repo.resend_invite(user.id, body.token)
        return _invite_response(invite.to_public_dict())
    except FriendshipError as exc:
        _raise(exc)
        raise  # pragma: no cover


@router.delete(
    "/{friend_id}/revoke",
    status_code=status.HTTP_204_NO_CONTENT,
    summary="解除合盤 — soft revoke (idempotent; clears shared access)",
    response_class=Response,
)
@router.post(
    "/{friend_id}/revoke",
    status_code=status.HTTP_204_NO_CONTENT,
    summary="解除合盤 — soft revoke via POST (idempotent)",
    response_class=Response,
)
def revoke_friend_soft(
    friend_id: UUID,
    user: Annotated[AuthUser, Depends(require_user)],
    repo: Annotated[MemoryFriendshipRepository, Depends(get_friendship_repo)],
) -> Response:
    """NS-146: agency exit — always 204, even when already disconnected."""
    repo.revoke_friend(user.id, friend_id)
    return Response(status_code=status.HTTP_204_NO_CONTENT)


@router.delete(
    "/{friend_id}",
    status_code=status.HTTP_204_NO_CONTENT,
    summary="Revoke / remove friend — clears shared chart access (alias of /revoke)",
    response_class=Response,
)
def revoke_friend(
    friend_id: UUID,
    user: Annotated[AuthUser, Depends(require_user)],
    repo: Annotated[MemoryFriendshipRepository, Depends(get_friendship_repo)],
) -> Response:
    """Legacy DELETE path — same idempotent soft revoke as ``/{id}/revoke``."""
    repo.revoke_friend(user.id, friend_id)
    return Response(status_code=status.HTTP_204_NO_CONTENT)


@router.put(
    "/contacts-sync",
    response_model=ContactsSyncResponse,
    summary="Opt-in contacts sync (never auto-sends invites)",
)
def put_contacts_sync(
    body: ContactsSyncRequest,
    user: Annotated[AuthUser, Depends(require_user)],
    repo: Annotated[MemoryFriendshipRepository, Depends(get_friendship_repo)],
) -> ContactsSyncResponse:
    pref = repo.set_contacts_opt_in(user.id, opt_in=body.opt_in)
    return ContactsSyncResponse(opt_in=pref.opt_in, auto_send_invites=False)
