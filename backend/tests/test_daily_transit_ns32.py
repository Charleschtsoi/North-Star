"""Tests for NS-32: unified daily fortune — 八字流日 + 紫微流日.

Covers every acceptance criterion:
  AC1: Show today's 干支 vs 八字 interaction
  AC2: Show today's 紫微流日 vs 命盤
  AC3: Unified scores: 事業/財運/感情/健康
  AC4: AI one-liner in Co-Star-style tone
  AC5: 宜忌 list
  AC6: Free tier: 1 category OK (schema supports it; gating is NS-42)
"""

from __future__ import annotations

from datetime import date

import pytest

from engine.bazi.chart import BirthInput, CalendarKind, Gender
from engine.daily.transit import (
    CATEGORY_IDS,
    DailyTransitError,
    DailyTransitResult,
    compute_daily_transit,
    serialize_daily_transit,
)


# Alex reference: 1990-02-04 10:30 HK
ALEX_BIRTH = BirthInput(
    calendar=CalendarKind.SOLAR,
    year=1990,
    month=2,
    day=4,
    hour=10,
    minute=30,
    gender=Gender.MALE,
    latitude=22.3193,
    longitude=114.1694,
    timezone_name="Asia/Hong_Kong",
)

# Jordan reference: 1985-08-15 14:00 Taipei
JORDAN_BIRTH = BirthInput(
    calendar=CalendarKind.SOLAR,
    year=1985,
    month=8,
    day=15,
    hour=14,
    minute=0,
    gender=Gender.FEMALE,
    latitude=25.0330,
    longitude=121.5654,
    timezone_name="Asia/Taipei",
)

FIXED_DATE = date(2026, 9, 3)


class TestComputeDailyTransit:
    """Core transit engine tests."""

    def test_returns_result(self):
        result = compute_daily_transit(ALEX_BIRTH, FIXED_DATE)
        assert isinstance(result, DailyTransitResult)

    def test_transit_date_matches(self):
        result = compute_daily_transit(ALEX_BIRTH, FIXED_DATE)
        assert result.transit_date == FIXED_DATE

    def test_day_ganzhi_is_valid(self):
        """AC1: day 干支 is computed."""
        result = compute_daily_transit(ALEX_BIRTH, FIXED_DATE)
        assert 0 <= result.day_ganzhi.stem_index <= 9
        assert 0 <= result.day_ganzhi.branch_index <= 11
        assert len(result.day_ganzhi.label) == 2

    def test_ten_god_present(self):
        """AC1: 十神 interaction vs natal 日主."""
        result = compute_daily_transit(ALEX_BIRTH, FIXED_DATE)
        assert result.ten_god_name
        assert result.ten_god_group in ("比劫", "食傷", "財才", "官殺", "印綬")

    def test_day_master_label(self):
        result = compute_daily_transit(ALEX_BIRTH, FIXED_DATE)
        assert len(result.day_master) == 2
        assert result.day_master[1] in "木火土金水"

    def test_liuri_palace_present(self):
        """AC2: 紫微流日宮 is identified."""
        result = compute_daily_transit(ALEX_BIRTH, FIXED_DATE)
        assert result.liuri_palace_name in (
            "命宮", "兄弟", "夫妻", "子女", "財帛", "疾厄",
            "遷移", "交友", "事業", "田宅", "福德", "父母",
        )
        assert 0 <= result.liuri_palace_branch_index <= 11

    def test_liuri_palace_stars_list(self):
        """AC2: palace stars list is returned."""
        result = compute_daily_transit(ALEX_BIRTH, FIXED_DATE)
        assert isinstance(result.liuri_palace_stars, list)

    def test_four_category_scores(self):
        """AC3: unified scores for all four categories."""
        result = compute_daily_transit(ALEX_BIRTH, FIXED_DATE)
        assert set(result.scores.keys()) == set(CATEGORY_IDS)
        for cat in CATEGORY_IDS:
            assert 35 <= result.scores[cat] <= 95

    def test_one_liner_present(self):
        """AC4: AI one-liner."""
        result = compute_daily_transit(ALEX_BIRTH, FIXED_DATE)
        assert result.one_liner
        assert "流日" in result.one_liner

    def test_yi_ji_lists(self):
        """AC5: 宜忌 lists are non-empty."""
        result = compute_daily_transit(ALEX_BIRTH, FIXED_DATE)
        assert len(result.yi_list) >= 1
        assert len(result.ji_list) >= 1

    def test_jordan_different_from_alex(self):
        """Different birth data produces different results."""
        alex = compute_daily_transit(ALEX_BIRTH, FIXED_DATE)
        jordan = compute_daily_transit(JORDAN_BIRTH, FIXED_DATE)
        # Same day but different natal charts = different ten_god or palace
        assert (
            alex.ten_god_name != jordan.ten_god_name
            or alex.liuri_palace_name != jordan.liuri_palace_name
            or alex.scores != jordan.scores
        )

    def test_different_dates_produce_different_ganzhi(self):
        r1 = compute_daily_transit(ALEX_BIRTH, date(2026, 9, 3))
        r2 = compute_daily_transit(ALEX_BIRTH, date(2026, 9, 4))
        assert r1.day_ganzhi.label != r2.day_ganzhi.label


class TestSerializeDailyTransit:
    """Serialization tests."""

    def test_schema_fields(self):
        result = compute_daily_transit(ALEX_BIRTH, FIXED_DATE)
        payload = serialize_daily_transit(result)
        assert payload["version"] == 1
        assert payload["schema"] == "daily_transit"
        assert "algorithm" in payload

    def test_categories_structure(self):
        """AC3: categories array with id/name_zh/score."""
        result = compute_daily_transit(ALEX_BIRTH, FIXED_DATE)
        payload = serialize_daily_transit(result)
        cats = payload["categories"]
        assert len(cats) == 4
        for cat in cats:
            assert "id" in cat
            assert "name_zh" in cat
            assert "score" in cat
            assert 35 <= cat["score"] <= 95

    def test_bazi_transit_block(self):
        """AC1: bazi_transit contains ten_god info."""
        result = compute_daily_transit(ALEX_BIRTH, FIXED_DATE)
        payload = serialize_daily_transit(result)
        bt = payload["bazi_transit"]
        assert "ten_god" in bt
        assert "ten_god_group" in bt

    def test_ziwei_transit_block(self):
        """AC2: ziwei_transit contains palace info."""
        result = compute_daily_transit(ALEX_BIRTH, FIXED_DATE)
        payload = serialize_daily_transit(result)
        zt = payload["ziwei_transit"]
        assert "liuri_palace" in zt
        assert "liuri_palace_stars" in zt

    def test_yi_ji_in_payload(self):
        """AC5: 宜忌 in serialized output."""
        result = compute_daily_transit(ALEX_BIRTH, FIXED_DATE)
        payload = serialize_daily_transit(result)
        assert len(payload["yi"]) >= 1
        assert len(payload["ji"]) >= 1

    def test_one_liner_in_payload(self):
        """AC4: one-liner in serialized output."""
        result = compute_daily_transit(ALEX_BIRTH, FIXED_DATE)
        payload = serialize_daily_transit(result)
        assert payload["one_liner"]

    def test_day_ganzhi_serialized(self):
        result = compute_daily_transit(ALEX_BIRTH, FIXED_DATE)
        payload = serialize_daily_transit(result)
        gz = payload["day_ganzhi"]
        assert "label" in gz
        assert "stem" in gz
        assert "branch" in gz

    def test_transit_date_iso(self):
        result = compute_daily_transit(ALEX_BIRTH, FIXED_DATE)
        payload = serialize_daily_transit(result)
        assert payload["transit_date"] == "2026-09-03"


class TestDailyFortuneAPI:
    """API integration tests using FastAPI TestClient."""

    @pytest.fixture(autouse=True)
    def _client(self):
        from fastapi.testclient import TestClient
        from app.main import app
        self.client = TestClient(app)

    def _post(self, **overrides):
        body = {
            "calendar": "solar",
            "year": 1990,
            "month": 2,
            "day": 4,
            "hour": 10,
            "minute": 30,
            "gender": "male",
            "latitude": 22.3193,
            "longitude": 114.1694,
            "timezone_name": "Asia/Hong_Kong",
            "transit_date": "2026-09-03",
        }
        body.update(overrides)
        return self.client.post("/daily/fortune", json=body)

    def test_200_response(self):
        resp = self._post()
        assert resp.status_code == 200

    def test_response_schema(self):
        resp = self._post()
        data = resp.json()
        assert data["schema"] == "daily_transit"
        assert data["version"] == 1

    def test_categories_in_response(self):
        """AC3: four category scores in API response."""
        resp = self._post()
        cats = resp.json()["categories"]
        ids = {c["id"] for c in cats}
        assert ids == {"career", "finance", "love", "health"}

    def test_yi_ji_in_response(self):
        """AC5: 宜忌 in API response."""
        resp = self._post()
        data = resp.json()
        assert len(data["yi"]) >= 1
        assert len(data["ji"]) >= 1

    def test_one_liner_in_response(self):
        """AC4: one-liner in API response."""
        resp = self._post()
        assert resp.json()["one_liner"]

    def test_bazi_transit_in_response(self):
        """AC1: 八字 transit info."""
        resp = self._post()
        bt = resp.json()["bazi_transit"]
        assert bt["ten_god"]
        assert bt["ten_god_group"]

    def test_ziwei_transit_in_response(self):
        """AC2: 紫微 transit info."""
        resp = self._post()
        zt = resp.json()["ziwei_transit"]
        assert zt["liuri_palace"]

    def test_invalid_date_422(self):
        resp = self._post(transit_date="not-a-date")
        assert resp.status_code == 422

    def test_default_date_when_omitted(self):
        resp = self.client.post("/daily/fortune", json={
            "calendar": "solar",
            "year": 1990, "month": 2, "day": 4,
            "hour": 10, "minute": 30,
            "gender": "male",
            "latitude": 22.3193, "longitude": 114.1694,
            "timezone_name": "Asia/Hong_Kong",
        })
        assert resp.status_code == 200
        assert resp.json()["transit_date"]

    def test_free_tier_category_count(self):
        """AC6: schema returns all 4 categories; gating is client-side (NS-42)."""
        resp = self._post()
        assert len(resp.json()["categories"]) == 4
