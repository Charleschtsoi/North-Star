"""Auth domain service — Apple login upsert + JWT issuance (NS-04)."""

from __future__ import annotations

import threading
import uuid
from dataclasses import dataclass
from typing import Protocol
from uuid import UUID

from sqlalchemy import select
from sqlalchemy.orm import Session

from app.auth.apple import AppleAuthError, AppleIdentity, verify_apple_identity_token
from app.auth.jwt_tokens import TokenError, decode_access_token, issue_access_token
from app.config import Settings, get_settings
from app.models.user import User


@dataclass(frozen=True, slots=True)
class AuthUser:
    """Public user projection returned by auth endpoints."""

    id: UUID
    apple_sub: str
    email: str | None
    display_name: str | None
    locale: str
    is_new: bool = False


@dataclass(frozen=True, slots=True)
class AuthSession:
    """JWT session payload after successful Sign in with Apple."""

    access_token: str
    token_type: str
    expires_in: int
    user: AuthUser


class UserStore(Protocol):
    """Persistence port for Apple login upserts."""

    def upsert_apple_user(
        self,
        *,
        apple_sub: str,
        email: str | None,
        display_name: str | None,
    ) -> AuthUser:
        ...

    def get_by_id(self, user_id: UUID) -> AuthUser | None:
        ...


class InMemoryUserStore:
    """Thread-safe in-memory store for tests / local without Postgres."""

    def __init__(self) -> None:
        self._lock = threading.Lock()
        self._by_id: dict[UUID, AuthUser] = {}
        self._by_apple: dict[str, UUID] = {}

    def clear(self) -> None:
        with self._lock:
            self._by_id.clear()
            self._by_apple.clear()

    def upsert_apple_user(
        self,
        *,
        apple_sub: str,
        email: str | None,
        display_name: str | None,
    ) -> AuthUser:
        with self._lock:
            existing_id = self._by_apple.get(apple_sub)
            if existing_id is not None:
                prev = self._by_id[existing_id]
                updated = AuthUser(
                    id=prev.id,
                    apple_sub=apple_sub,
                    email=email if email is not None else prev.email,
                    display_name=(
                        display_name if display_name is not None else prev.display_name
                    ),
                    locale=prev.locale,
                    is_new=False,
                )
                self._by_id[prev.id] = updated
                return updated

            user_id = uuid.uuid4()
            created = AuthUser(
                id=user_id,
                apple_sub=apple_sub,
                email=email,
                display_name=display_name,
                locale="zh-TW",
                is_new=True,
            )
            self._by_id[user_id] = created
            self._by_apple[apple_sub] = user_id
            return created

    def get_by_id(self, user_id: UUID) -> AuthUser | None:
        with self._lock:
            user = self._by_id.get(user_id)
            if user is None:
                return None
            return AuthUser(
                id=user.id,
                apple_sub=user.apple_sub,
                email=user.email,
                display_name=user.display_name,
                locale=user.locale,
                is_new=False,
            )


class SqlAlchemyUserStore:
    """Persist Apple users into the ``users`` table (NS-03 schema)."""

    def __init__(self, session: Session) -> None:
        self._session = session

    def upsert_apple_user(
        self,
        *,
        apple_sub: str,
        email: str | None,
        display_name: str | None,
    ) -> AuthUser:
        row = self._session.scalar(select(User).where(User.apple_sub == apple_sub))
        if row is None:
            row = User(
                apple_sub=apple_sub,
                email=email,
                display_name=display_name,
                locale="zh-TW",
            )
            self._session.add(row)
            self._session.flush()
            is_new = True
        else:
            if email is not None:
                row.email = email
            if display_name is not None:
                row.display_name = display_name
            self._session.flush()
            is_new = False
        return AuthUser(
            id=row.id,
            apple_sub=row.apple_sub or apple_sub,
            email=row.email,
            display_name=row.display_name,
            locale=row.locale,
            is_new=is_new,
        )

    def get_by_id(self, user_id: UUID) -> AuthUser | None:
        row = self._session.get(User, user_id)
        if row is None or not row.apple_sub:
            return None
        return AuthUser(
            id=row.id,
            apple_sub=row.apple_sub,
            email=row.email,
            display_name=row.display_name,
            locale=row.locale,
            is_new=False,
        )


_MEMORY_STORE = InMemoryUserStore()


def get_memory_user_store() -> InMemoryUserStore:
    return _MEMORY_STORE


class AuthService:
    """Orchestrates Apple verify → user upsert → JWT issue."""

    def __init__(
        self,
        store: UserStore,
        *,
        settings: Settings | None = None,
    ) -> None:
        self._store = store
        self._settings = settings or get_settings()

    def login_with_apple(
        self,
        *,
        identity_token: str,
        display_name: str | None = None,
        email_hint: str | None = None,
    ) -> AuthSession:
        identity = verify_apple_identity_token(
            identity_token, settings=self._settings
        )
        email = identity.email or email_hint
        user = self._store.upsert_apple_user(
            apple_sub=identity.sub,
            email=email,
            display_name=display_name,
        )
        token = issue_access_token(user.id, settings=self._settings)
        return AuthSession(
            access_token=token,
            token_type="bearer",
            expires_in=self._settings.jwt_expire_minutes * 60,
            user=user,
        )

    def user_from_token(self, token: str) -> AuthUser:
        try:
            payload = decode_access_token(token, settings=self._settings)
        except TokenError as exc:
            raise PermissionError(str(exc)) from exc
        try:
            user_id = UUID(str(payload["sub"]))
        except (KeyError, ValueError) as exc:
            raise PermissionError("invalid subject") from exc
        user = self._store.get_by_id(user_id)
        if user is None:
            raise PermissionError("user not found")
        return user

    @staticmethod
    def describe_apple_identity(identity: AppleIdentity) -> dict[str, str | None]:
        return {"sub": identity.sub, "email": identity.email}


def get_auth_service() -> AuthService:
    """Default FastAPI dependency — in-memory store (set AUTH_PERSIST_DB for SQL)."""
    return AuthService(get_memory_user_store(), settings=get_settings())


__all__ = [
    "AuthService",
    "AuthSession",
    "AuthUser",
    "AppleAuthError",
    "InMemoryUserStore",
    "SqlAlchemyUserStore",
    "UserStore",
    "get_auth_service",
    "get_memory_user_store",
]
