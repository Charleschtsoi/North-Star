"""NS-48 — Settings 四化派別 (API + iOS source contracts).

Acceptance criteria:
  AC1: Setting in Profile
  AC2: Regenerates chart with selected table
  AC3: Custom mapping UI for advanced users
  AC4: Default remains 中州派
"""

from __future__ import annotations

from pathlib import Path

import pytest
from fastapi.testclient import TestClient

from app.chart_cache import reset_chart_cache
from app.main import create_app
from app.services.profile_settings import reset_profile_settings_repo
from engine.ziwei.sihua import default_custom_table

REPO_ROOT = Path(__file__).resolve().parents[2]
IOS = REPO_ROOT / "ios" / "NorthStar"
IOS_TESTS = REPO_ROOT / "ios" / "NorthStarTests"

_SAMPLE = {
    "calendar": "solar",
    "year": 1990,
    "month": 7,
    "day": 18,
    "hour": 14,
    "minute": 5,
    "gender": "male",
    "latitude": 22.3193,
    "longitude": 114.1694,
    "timezone_name": "Asia/Hong_Kong",
}


@pytest.fixture(autouse=True)
def _reset():
    reset_profile_settings_repo()
    reset_chart_cache()
    yield
    reset_profile_settings_repo()
    reset_chart_cache()


@pytest.fixture
def client() -> TestClient:
    return TestClient(create_app())


def _login(client: TestClient, sub: str = "sihua-school-user") -> str:
    resp = client.post(
        "/auth/apple",
        json={"identity_token": f"mock.{sub}.sihua@privaterelay.appleid.com"},
    )
    assert resp.status_code == 200, resp.text
    return resp.json()["access_token"]


# --- AC4: Default 中州派 ---


class TestDefaultZhongzhou:
    def test_profile_settings_default_school(self, client: TestClient):
        token = _login(client)
        resp = client.get(
            "/profile/settings",
            headers={"Authorization": f"Bearer {token}"},
        )
        assert resp.status_code == 200
        body = resp.json()
        assert body["sihua_school"] == "zhongzhou"
        assert body["sihua_custom_table"] is None

    def test_chart_generate_default_school(self, client: TestClient):
        resp = client.post("/charts/generate", json=_SAMPLE)
        assert resp.status_code == 200, resp.text
        assert resp.json()["ziwei"]["sihua"]["school"] == "zhongzhou"


# --- AC1: Setting in Profile ---


class TestProfileSihuaSetting:
    def test_patch_school_to_sanhe(self, client: TestClient):
        token = _login(client)
        headers = {"Authorization": f"Bearer {token}"}
        patched = client.patch(
            "/profile/settings",
            headers=headers,
            json={"sihua_school": "sanhe"},
        )
        assert patched.status_code == 200, patched.text
        assert patched.json()["sihua_school"] == "sanhe"

        again = client.get("/profile/settings", headers=headers)
        assert again.json()["sihua_school"] == "sanhe"

    def test_patch_custom_seeds_table(self, client: TestClient):
        token = _login(client)
        headers = {"Authorization": f"Bearer {token}"}
        patched = client.patch(
            "/profile/settings",
            headers=headers,
            json={"sihua_school": "custom"},
        )
        assert patched.status_code == 200, patched.text
        body = patched.json()
        assert body["sihua_school"] == "custom"
        assert body["sihua_custom_table"] is not None
        assert body["sihua_custom_table"]["甲"]["lu"] == "廉貞"

    def test_patch_custom_table(self, client: TestClient):
        token = _login(client)
        headers = {"Authorization": f"Bearer {token}"}
        table = default_custom_table()
        table["甲"]["lu"] = "紫微"
        patched = client.patch(
            "/profile/settings",
            headers=headers,
            json={"sihua_school": "custom", "sihua_custom_table": table},
        )
        assert patched.status_code == 200, patched.text
        assert patched.json()["sihua_custom_table"]["甲"]["lu"] == "紫微"


# --- AC2: Regenerates chart with selected table ---


class TestChartSchoolRegen:
    def test_sanhe_chart_differs_from_zhongzhou(self, client: TestClient):
        zz = client.post(
            "/charts/generate",
            json={**_SAMPLE, "sihua_school": "zhongzhou"},
        )
        sh = client.post(
            "/charts/generate",
            json={**_SAMPLE, "sihua_school": "sanhe"},
        )
        assert zz.status_code == 200 and sh.status_code == 200
        zz_ke = zz.json()["ziwei"]["sihua"]["by_kind"]["ke"]["star_name_zh"]
        sh_ke = sh.json()["ziwei"]["sihua"]["by_kind"]["ke"]["star_name_zh"]
        assert zz.json()["ziwei"]["sihua"]["school"] == "zhongzhou"
        assert sh.json()["ziwei"]["sihua"]["school"] == "sanhe"
        assert zz_ke != sh_ke  # 1990 庚 — 太陰 vs 天府

    def test_custom_chart_uses_table(self, client: TestClient):
        table = default_custom_table()
        table["庚"]["ke"] = "紫微"
        resp = client.post(
            "/charts/generate",
            json={
                **_SAMPLE,
                "sihua_school": "custom",
                "sihua_custom_table": table,
            },
        )
        assert resp.status_code == 200, resp.text
        body = resp.json()
        assert body["ziwei"]["sihua"]["school"] == "custom"
        assert body["ziwei"]["sihua"]["by_kind"]["ke"]["star_name_zh"] == "紫微"

    def test_custom_without_table_rejected(self, client: TestClient):
        resp = client.post(
            "/charts/generate",
            json={**_SAMPLE, "sihua_school": "custom"},
        )
        assert resp.status_code == 422


# --- AC1/AC3: iOS source contracts ---


class TestIOSSourceContracts:
    def test_profile_has_sihua_school_section(self):
        profile = (IOS / "Views" / "ProfileView.swift").read_text(encoding="utf-8")
        assert "四化派別" in profile
        assert "SiHuaSchoolSettingsView" in profile

    def test_custom_mapping_view_exists(self):
        path = IOS / "Views" / "SiHuaSchoolSettingsView.swift"
        assert path.is_file()
        text = path.read_text(encoding="utf-8")
        assert "自訂" in text
        assert "中州派" in text
        assert "三合派" in text
        assert "化祿" in text
        assert "sihuaCustomTable" in text or "customTable" in text

    def test_preferences_store_default_zhongzhou(self):
        store = (IOS / "App" / "AppPreferencesStore.swift").read_text(encoding="utf-8")
        assert "SihuaSchool" in store
        assert "zhongzhou" in store
        assert "中州派" in store

    def test_generate_request_uses_preference_school(self):
        profile = (IOS / "Models" / "LocalUserProfile.swift").read_text(
            encoding="utf-8"
        )
        # Must not hard-code only zhongzhou anymore — pass school through.
        assert "sihuaSchool:" in profile
        assert "sihuaCustomTable" in profile or "sihua_custom_table" in (
            IOS / "Models" / "DualChart.swift"
        ).read_text(encoding="utf-8")

    def test_xctest_suite_present(self):
        tests = IOS_TESTS / "SiHuaSchoolSettingsTests.swift"
        assert tests.is_file()
        text = tests.read_text(encoding="utf-8")
        assert "中州派" in text
        assert "三合派" in text
