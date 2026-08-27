"""NS-20 — unified chart API tests."""

from __future__ import annotations

from fastapi.testclient import TestClient

from app.main import create_app
from engine.bazi.chart import BirthInput, CalendarKind, Gender
from engine.dual import generate_dual_chart


def test_generate_dual_chart_identity() -> None:
    birth = BirthInput(
        calendar=CalendarKind.SOLAR,
        year=1990,
        month=5,
        day=15,
        hour=14,
        minute=30,
        gender=Gender.MALE,
        latitude=22.3193,
        longitude=114.1694,
        timezone_name="Asia/Hong_Kong",
    )
    payload = generate_dual_chart(birth)
    assert payload["schema"] == "dual_chart"
    assert "bazi" in payload and "ziwei" in payload
    assert payload["bazi"]["labels"]["day"]
    assert len(payload["ziwei"]["palaces"]) == 12
    assert payload["identity"]["day_master"]
    assert isinstance(payload["identity"]["ming_gong_stars"], list)


def test_charts_generate_http() -> None:
    client = TestClient(create_app())
    response = client.post(
        "/charts/generate",
        json={
            "calendar": "solar",
            "year": 1990,
            "month": 5,
            "day": 15,
            "hour": 14,
            "minute": 30,
            "gender": "female",
            "latitude": 25.033,
            "longitude": 121.5654,
            "timezone_name": "Asia/Taipei",
        },
    )
    assert response.status_code == 200, response.text
    body = response.json()
    assert body["schema"] == "dual_chart"
    assert body["bazi"]["gender"] == "female"
    assert body["ziwei"]["sihua"]["school"] == "zhongzhou"
    assert len(body["ziwei"]["major_stars"]) == 14


def test_charts_generate_rejects_bad_date() -> None:
    client = TestClient(create_app())
    response = client.post(
        "/charts/generate",
        json={
            "calendar": "solar",
            "year": 1990,
            "month": 2,
            "day": 30,
            "hour": 12,
            "minute": 0,
            "gender": "male",
            "latitude": 1.35,
            "longitude": 103.82,
            "timezone_name": "Asia/Singapore",
        },
    )
    assert response.status_code == 422


def test_charts_dingpan_http_ns23() -> None:
    """NS-23: POST /charts/dingpan returns current + adjacent 時辰 variants."""
    client = TestClient(create_app())
    response = client.post(
        "/charts/dingpan",
        json={
            "calendar": "solar",
            "year": 1990,
            "month": 5,
            "day": 15,
            "hour": 12,
            "minute": 0,
            "gender": "female",
            "latitude": 25.033,
            "longitude": 121.5654,
            "timezone_name": "Asia/Taipei",
        },
    )
    assert response.status_code == 200, response.text
    body = response.json()
    assert body["schema"] == "dingpan_assist"
    assert len(body["variants"]) == 3
    assert body["variants"][1]["is_current"] is True
    assert "ming_gong_branch" in body["variants"][0]
    assert "changes" in body["variants"][0]
    assert "ming_gong_changed" in body["variants"][0]["changes"]
