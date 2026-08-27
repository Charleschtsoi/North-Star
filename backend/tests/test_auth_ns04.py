"""NS-04 acceptance tests — Sign in with Apple + JWT session."""

from __future__ import annotations

import uuid
from pathlib import Path

import jwt
import pytest
from fastapi.testclient import TestClient

from app.auth.apple import AppleAuthError, verify_apple_identity_token
from app.auth.firebase_stub import StubFirebaseAuthWrapper, get_firebase_auth_wrapper
from app.auth.jwt_tokens import TokenError, decode_access_token, issue_access_token
from app.auth.service import AuthService, InMemoryUserStore, get_memory_user_store
from app.config import get_settings, reset_settings_cache
from app.main import create_app

REPO_ROOT = Path(__file__).resolve().parents[2]
IOS_AUTH = REPO_ROOT / "ios" / "NorthStar" / "Auth"
IOS_SIGN_IN = REPO_ROOT / "ios" / "NorthStar" / "Views" / "SignInView.swift"
ENTITLEMENTS = REPO_ROOT / "ios" / "NorthStar" / "NorthStar.entitlements"
PROJECT_YML = REPO_ROOT / "ios" / "project.yml"


@pytest.fixture(autouse=True)
def _fresh_memory_store(monkeypatch: pytest.MonkeyPatch) -> None:
    monkeypatch.setenv("APP_ENV", "dev")
    monkeypatch.setenv("APPLE_AUTH_MODE", "mock")
    monkeypatch.setenv("AUTH_PERSIST_DB", "false")
    monkeypatch.setenv("JWT_SECRET", "test-jwt-secret-ns04")
    reset_settings_cache()
    get_memory_user_store().clear()
    yield
    get_memory_user_store().clear()
    reset_settings_cache()


@pytest.fixture
def client() -> TestClient:
    return TestClient(create_app())


# --- AC: Backend issues JWT; protected routes reject unauthenticated calls ---


def test_jwt_issue_and_decode_roundtrip() -> None:
    user_id = uuid.uuid4()
    token = issue_access_token(user_id)
    payload = decode_access_token(token)
    assert payload["sub"] == str(user_id)
    assert payload["typ"] == "access"


def test_jwt_rejects_tampered_token() -> None:
    token = issue_access_token(uuid.uuid4())
    bad = token[:-4] + "dead"
    with pytest.raises(TokenError):
        decode_access_token(bad)


def test_protected_me_rejects_missing_auth(client: TestClient) -> None:
    response = client.get("/auth/me")
    assert response.status_code == 401
    assert "Authentication required" in response.json()["detail"]


def test_protected_me_rejects_invalid_bearer(client: TestClient) -> None:
    response = client.get(
        "/auth/me",
        headers={"Authorization": "Bearer not-a-jwt"},
    )
    assert response.status_code == 401


# --- AC: User row created/upserted on first login ---


def test_apple_login_creates_user_and_issues_jwt(client: TestClient) -> None:
    response = client.post(
        "/auth/apple",
        json={
            "identity_token": "mock.apple-sub-001.user@privaterelay.appleid.com",
            "full_name": "北辰用戶",
            "email": "user@privaterelay.appleid.com",
        },
    )
    assert response.status_code == 200, response.text
    body = response.json()
    assert body["token_type"] == "bearer"
    assert body["access_token"]
    assert body["expires_in"] > 0
    assert body["user"]["is_new"] is True
    assert body["user"]["apple_sub"] == "apple-sub-001"
    assert body["user"]["email"] == "user@privaterelay.appleid.com"
    assert body["user"]["display_name"] == "北辰用戶"
    assert body["user"]["locale"] == "zh-TW"

    # Protected route accepts the JWT.
    me = client.get(
        "/auth/me",
        headers={"Authorization": f"Bearer {body['access_token']}"},
    )
    assert me.status_code == 200
    assert me.json()["id"] == body["user"]["id"]
    assert me.json()["apple_sub"] == "apple-sub-001"


def test_apple_login_upserts_same_apple_sub(client: TestClient) -> None:
    first = client.post(
        "/auth/apple",
        json={"identity_token": "mock.same-sub", "full_name": "第一次"},
    )
    assert first.status_code == 200
    user_id = first.json()["user"]["id"]
    assert first.json()["user"]["is_new"] is True

    second = client.post(
        "/auth/apple",
        json={"identity_token": "mock.same-sub", "full_name": "第二次"},
    )
    assert second.status_code == 200
    assert second.json()["user"]["id"] == user_id
    assert second.json()["user"]["is_new"] is False
    assert second.json()["user"]["display_name"] == "第二次"
    assert len(get_memory_user_store()._by_id) == 1


def test_apple_rejects_non_mock_token_in_mock_mode(client: TestClient) -> None:
    response = client.post(
        "/auth/apple",
        json={"identity_token": "eyJhbGciOiJSUzI1NiJ9.fake.sig"},
    )
    assert response.status_code == 401


def test_verify_mock_token_helpers() -> None:
    identity = verify_apple_identity_token("mock.abc123.a@b.com")
    assert identity.sub == "abc123"
    assert identity.email == "a@b.com"
    with pytest.raises(AppleAuthError):
        verify_apple_identity_token("not-mock")


# --- AC: Logout clears local session (server acknowledges; client deletes token) ---


def test_logout_requires_auth_then_acknowledges(client: TestClient) -> None:
    assert client.post("/auth/logout").status_code == 401
    login = client.post(
        "/auth/apple",
        json={"identity_token": "mock.logout-user"},
    )
    token = login.json()["access_token"]
    response = client.post(
        "/auth/logout",
        headers={"Authorization": f"Bearer {token}"},
    )
    assert response.status_code == 200
    assert response.json()["ok"] is True


# --- AC: (Stretch) Firebase Auth wrapper ready for Google/WeChat later ---


def test_firebase_stub_not_configured_by_default() -> None:
    wrapper = get_firebase_auth_wrapper()
    assert isinstance(wrapper, StubFirebaseAuthWrapper)
    assert wrapper.is_configured() is False
    with pytest.raises(NotImplementedError):
        wrapper.verify_id_token("fake")


def test_firebase_status_endpoint(client: TestClient) -> None:
    response = client.get("/auth/firebase/status")
    assert response.status_code == 200
    body = response.json()
    assert body["configured"] is False
    assert "apple" in body["providers_ready"]
    assert "Google/WeChat" in body["note"]


# --- AC: Sign in with Apple works on iOS (source + entitlements smoke) ---


def test_ios_sign_in_with_apple_sources_exist() -> None:
    assert (IOS_AUTH / "AppleSignInCoordinator.swift").is_file()
    assert (IOS_AUTH / "AuthSessionStore.swift").is_file()
    assert (IOS_AUTH / "FirebaseAuthWrapper.swift").is_file()
    assert IOS_SIGN_IN.is_file()
    assert ENTITLEMENTS.is_file()

    coordinator = (IOS_AUTH / "AppleSignInCoordinator.swift").read_text(encoding="utf-8")
    assert "ASAuthorizationAppleIDProvider" in coordinator
    assert "SignInWithApple" in coordinator or "AppleID" in coordinator

    session = (IOS_AUTH / "AuthSessionStore.swift").read_text(encoding="utf-8")
    assert "logout" in session.lower()
    assert "accessToken" in session or "access_token" in session

    sign_in = IOS_SIGN_IN.read_text(encoding="utf-8")
    assert "SignInWithAppleButton" in sign_in or "AppleSignIn" in sign_in

    entitlements = ENTITLEMENTS.read_text(encoding="utf-8")
    assert "com.apple.developer.applesignin" in entitlements

    project = PROJECT_YML.read_text(encoding="utf-8")
    assert "NorthStar.entitlements" in project
    assert "AuthenticationServices" in project or "CODE_SIGN_ENTITLEMENTS" in project


def test_auth_service_unit_upsert() -> None:
    store = InMemoryUserStore()
    service = AuthService(store, settings=get_settings())
    session = service.login_with_apple(identity_token="mock.unit-1.a@b.co", display_name="A")
    assert session.user.is_new is True
    again = service.login_with_apple(identity_token="mock.unit-1")
    assert again.user.is_new is False
    assert again.user.id == session.user.id
    # Token decodes with configured secret.
    claims = jwt.decode(
        session.access_token,
        get_settings().jwt_secret,
        algorithms=[get_settings().jwt_algorithm],
    )
    assert claims["sub"] == str(session.user.id)
