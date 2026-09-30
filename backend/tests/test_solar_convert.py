"""NS-53 — POST /api/v1/time/solar-convert API + OpenAPI contract.

Acceptance criteria:
  AC1: API accepts civil datetime + IANA timezone + lat/lng
  AC2: Calculation applies longitude offset + Equation of Time
  AC3: Response returns exact TST ISO datetime + offset minutes + 時辰 changed
  AC4: Golden tests for HK / SG / TW cities (Alex-class −23m cases)
  AC5: OpenAPI schema published; no separate deployable service
"""

from __future__ import annotations

from datetime import datetime

import pytest
from fastapi.testclient import TestClient

from app.main import create_app
from engine.calendar.true_solar import convert_true_solar

SOLAR_CONVERT_PATH = "/api/v1/time/solar-convert"

ALEX_HK = {
    "civil_datetime": "1992-07-18T14:05:00",
    "timezone": "Asia/Hong_Kong",
    "latitude": 22.3193,
    "longitude": 114.1694,
}

TAIPEI = {
    "civil_datetime": "1992-07-18T14:05:00",
    "timezone": "Asia/Taipei",
    "latitude": 25.0330,
    "longitude": 121.5654,
}

SINGAPORE = {
    "civil_datetime": "1992-07-18T14:05:00",
    "timezone": "Asia/Singapore",
    "latitude": 1.3521,
    "longitude": 103.8198,
}


@pytest.fixture()
def client() -> TestClient:
    return TestClient(create_app())


# --- AC1: Request contract ---


class TestSolarConvertRequestContract:
    def test_accepts_civil_tz_lat_lng(self, client: TestClient) -> None:
        response = client.post(SOLAR_CONVERT_PATH, json=ALEX_HK)
        assert response.status_code == 200, response.text
        body = response.json()
        assert "true_solar_datetime" in body
        assert body["timezone"] == "Asia/Hong_Kong"
        assert body["latitude"] == pytest.approx(22.3193)
        assert body["longitude"] == pytest.approx(114.1694)

    def test_rejects_unknown_timezone(self, client: TestClient) -> None:
        payload = {**ALEX_HK, "timezone": "Not/AZone"}
        response = client.post(SOLAR_CONVERT_PATH, json=payload)
        assert response.status_code == 422

    def test_rejects_out_of_range_latitude(self, client: TestClient) -> None:
        payload = {**ALEX_HK, "latitude": 99.0}
        response = client.post(SOLAR_CONVERT_PATH, json=payload)
        assert response.status_code == 422


# --- AC2 / AC3: Calculation + response fields ---


class TestSolarConvertResponseFields:
    def test_applies_longitude_and_eot(self, client: TestClient) -> None:
        response = client.post(SOLAR_CONVERT_PATH, json=ALEX_HK)
        assert response.status_code == 200
        body = response.json()
        assert body["total_offset_minutes"] == pytest.approx(
            body["longitude_offset_minutes"] + body["equation_of_time_minutes"]
        )
        assert body["equation_of_time_minutes"] != 0.0
        assert body["longitude_offset_minutes"] != 0.0

    def test_returns_iso_offset_and_shichen_flag(self, client: TestClient) -> None:
        response = client.post(SOLAR_CONVERT_PATH, json=ALEX_HK)
        body = response.json()
        assert "T" in body["true_solar_datetime"]
        assert isinstance(body["total_offset_minutes"], (int, float))
        assert isinstance(body["shichen_changed"], bool)
        assert body["civil_shichen"] in "子丑寅卯辰巳午未申酉戌亥"
        assert body["true_solar_shichen"] in "子丑寅卯辰巳午未申酉戌亥"
        assert body["shichen_changed"] == (
            body["civil_shichen"] != body["true_solar_shichen"]
        )

    def test_matches_engine_facade(self, client: TestClient) -> None:
        response = client.post(SOLAR_CONVERT_PATH, json=ALEX_HK)
        body = response.json()
        engine = convert_true_solar(
            datetime(1992, 7, 18, 14, 5, 0),
            latitude=22.3193,
            longitude=114.1694,
            timezone_name="Asia/Hong_Kong",
        )
        assert body["true_solar_datetime"] == engine.true_solar_datetime.isoformat()
        assert body["total_offset_minutes"] == pytest.approx(
            engine.total_offset_minutes
        )
        assert body["shichen_changed"] is engine.shichen_changed

    def test_shichen_flip_case(self, client: TestClient) -> None:
        """Civil 13:05 HKT → TST ~12:35 → 未→午."""
        payload = {
            **ALEX_HK,
            "civil_datetime": "1992-07-18T13:05:00",
        }
        response = client.post(SOLAR_CONVERT_PATH, json=payload)
        assert response.status_code == 200
        body = response.json()
        assert body["civil_shichen"] == "未"
        assert body["true_solar_shichen"] == "午"
        assert body["shichen_changed"] is True


# --- AC4: Golden cities ---


class TestGoldenCitiesHttp:
    def test_hong_kong_alex_class_minus_23(self, client: TestClient) -> None:
        response = client.post(SOLAR_CONVERT_PATH, json=ALEX_HK)
        body = response.json()
        assert body["longitude_offset_minutes"] == pytest.approx(-23.3224, abs=0.05)
        assert round(body["longitude_offset_minutes"]) == -23

    def test_taipei(self, client: TestClient) -> None:
        response = client.post(SOLAR_CONVERT_PATH, json=TAIPEI)
        body = response.json()
        assert body["longitude_offset_minutes"] == pytest.approx(6.2616, abs=0.05)

    def test_singapore(self, client: TestClient) -> None:
        response = client.post(SOLAR_CONVERT_PATH, json=SINGAPORE)
        body = response.json()
        assert body["longitude_offset_minutes"] == pytest.approx(-64.7208, abs=0.05)
        assert body["total_offset_minutes"] < -60


# --- AC5: OpenAPI / in-process ---


class TestOpenApiPublished:
    def test_openapi_lists_solar_convert(self, client: TestClient) -> None:
        response = client.get("/openapi.json")
        assert response.status_code == 200
        schema = response.json()
        assert SOLAR_CONVERT_PATH in schema["paths"]
        post = schema["paths"][SOLAR_CONVERT_PATH]["post"]
        assert "solar" in post["summary"].lower() or "真太陽" in post["summary"]
        # Request body schema is published (not a separate service).
        assert "requestBody" in post
        components = schema.get("components", {}).get("schemas", {})
        assert "SolarConvertRequest" in components
        assert "SolarConvertResponse" in components
        req_props = components["SolarConvertRequest"]["properties"]
        for key in ("civil_datetime", "timezone", "latitude", "longitude"):
            assert key in req_props
        resp_props = components["SolarConvertResponse"]["properties"]
        for key in (
            "true_solar_datetime",
            "total_offset_minutes",
            "shichen_changed",
        ):
            assert key in resp_props

    def test_time_tag_on_same_app(self, client: TestClient) -> None:
        """Endpoint lives on the NorthStar FastAPI app (same process)."""
        schema = client.get("/openapi.json").json()
        assert schema["info"]["title"].startswith("NorthStar")
        post = schema["paths"][SOLAR_CONVERT_PATH]["post"]
        assert "time" in post.get("tags", [])
