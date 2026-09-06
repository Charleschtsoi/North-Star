"""NS-37 — Profile settings + iOS source contracts.

Acceptance criteria:
  AC1: Edit birth data → regenerates charts
  AC2: 定盤輔助 entry point
  AC3: Notification preferences
  AC4: Language zh-TW primary; en secondary stub OK
  AC5: Dark/light mode (default dark)
  AC6: Saved charts for multiple people (at least self + 1)
"""

from __future__ import annotations

from pathlib import Path

import pytest
from fastapi.testclient import TestClient

from app.main import create_app
from app.services.profile_settings import reset_profile_settings_repo

REPO_ROOT = Path(__file__).resolve().parents[2]
IOS = REPO_ROOT / "ios" / "NorthStar"
IOS_TESTS = REPO_ROOT / "ios" / "NorthStarTests"


@pytest.fixture(autouse=True)
def _reset_profile_settings():
    reset_profile_settings_repo()
    yield
    reset_profile_settings_repo()


@pytest.fixture
def client() -> TestClient:
    return TestClient(create_app())


def _login(client: TestClient, sub: str = "profile-user-1") -> str:
    resp = client.post(
        "/auth/apple",
        json={"identity_token": f"mock.{sub}.profile@privaterelay.appleid.com"},
    )
    assert resp.status_code == 200, resp.text
    return resp.json()["access_token"]


class TestProfileSettingsAPI:
    def test_defaults_are_zh_tw_dark(self, client: TestClient):
        token = _login(client)
        resp = client.get(
            "/profile/settings",
            headers={"Authorization": f"Bearer {token}"},
        )
        assert resp.status_code == 200, resp.text
        body = resp.json()
        assert body["locale"] == "zh-TW"
        assert body["appearance"] == "dark"

    def test_patch_locale_and_appearance(self, client: TestClient):
        token = _login(client)
        headers = {"Authorization": f"Bearer {token}"}
        patched = client.patch(
            "/profile/settings",
            headers=headers,
            json={"locale": "en", "appearance": "light"},
        )
        assert patched.status_code == 200, patched.text
        assert patched.json()["locale"] == "en"
        assert patched.json()["appearance"] == "light"

        again = client.get("/profile/settings", headers=headers)
        assert again.json()["locale"] == "en"
        assert again.json()["appearance"] == "light"

    def test_settings_require_auth(self, client: TestClient):
        assert client.get("/profile/settings").status_code == 401
        assert (
            client.patch(
                "/profile/settings", json={"locale": "en"}
            ).status_code
            == 401
        )

    def test_rejects_invalid_locale(self, client: TestClient):
        token = _login(client, sub="profile-user-invalid")
        resp = client.patch(
            "/profile/settings",
            headers={"Authorization": f"Bearer {token}"},
            json={"locale": "fr"},
        )
        assert resp.status_code == 422


class TestProfileIOSContracts:
    def test_profile_view_covers_acceptance_hooks(self):
        profile = (IOS / "Views" / "ProfileView.swift").read_text(encoding="utf-8")
        assert "編輯出生資料" in profile
        assert "定盤輔助" in profile or "DingpanAssistView" in profile
        assert "DailyReminderScheduler" in profile
        assert "AppPreferencesStore" in profile
        assert "zh-TW" in (IOS / "App" / "AppPreferencesStore.swift").read_text(
            encoding="utf-8"
        )
        assert "Appearance" in profile or "appearance" in profile
        assert "已存命盤" in profile
        assert "新增命盤" in profile
        assert "ActiveProfileStore" in profile
        assert "applyBirthDataChange" in profile

    def test_multi_chart_model_fields(self):
        model = (IOS / "Models" / "LocalUserProfile.swift").read_text(encoding="utf-8")
        assert "isPrimary" in model
        assert "relationshipLabel" in model
        assert "chartListTitle" in model

    def test_birth_editor_regenerates_charts(self):
        editor = (IOS / "Views" / "BirthDataEditorView.swift").read_text(
            encoding="utf-8"
        )
        assert "applyBirthDataChange" in editor
        assert "BirthDataEditorView" in editor

    def test_unit_tests_exist(self):
        tests = (IOS_TESTS / "ProfileSettingsTests.swift").read_text(encoding="utf-8")
        for needle in (
            "testDefaultAppearanceIsDark",
            "testLanguageDefaultsToZhHant",
            "testActiveProfileFallsBackToPrimary",
            "testSavedChartsIncludeSelfAndOther",
            "testBirthEditTriggersRegenerationHook",
        ):
            assert needle in tests
