"""NS-20 — unified chart API tests (dual payload, Redis cache, OpenAPI, identity)."""

from __future__ import annotations

from pathlib import Path

from fastapi.testclient import TestClient

from app.chart_cache import (
    MemoryChartCache,
    chart_cache_key,
    get_cached_chart,
    normalize_birth_cache_parts,
    reset_chart_cache,
    set_cached_chart,
    set_chart_cache_for_tests,
)
from app.main import create_app
from engine.bazi.chart import BirthInput, CalendarKind, Gender
from engine.dual import generate_dual_chart

REPO_ROOT = Path(__file__).resolve().parents[2]
LATENCY_DOC = REPO_ROOT / "docs" / "api" / "charts_latency.md"

_SAMPLE = {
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
}


def _birth(**overrides: object) -> BirthInput:
    data = {
        "calendar": CalendarKind.SOLAR,
        "year": 1990,
        "month": 5,
        "day": 15,
        "hour": 14,
        "minute": 30,
        "gender": Gender.FEMALE,
        "latitude": 25.033,
        "longitude": 121.5654,
        "timezone_name": "Asia/Taipei",
    }
    data.update(overrides)
    return BirthInput(**data)  # type: ignore[arg-type]


def setup_function() -> None:
    reset_chart_cache()
    set_chart_cache_for_tests(MemoryChartCache())


def teardown_function() -> None:
    reset_chart_cache()


def test_generate_dual_chart_identity() -> None:
    """AC: Identity summary is 日主 + 命宮主星 combo."""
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
    summary = payload["identity"]["summary"]
    assert "·" in summary
    assert payload["identity"]["day_master"] in summary


def test_charts_generate_http() -> None:
    """AC: POST /charts/generate returns both 八字 + 紫微 JSON."""
    client = TestClient(create_app())
    response = client.post("/charts/generate", json=_SAMPLE)
    assert response.status_code == 200, response.text
    body = response.json()
    assert body["schema"] == "dual_chart"
    assert body["bazi"]["gender"] == "female"
    assert body["ziwei"]["sihua"]["school"] == "zhongzhou"
    assert len(body["ziwei"]["major_stars"]) == 14
    assert body["identity"]["summary"]
    assert "·" in body["identity"]["summary"]


def test_charts_generate_rejects_bad_date() -> None:
    client = TestClient(create_app())
    response = client.post(
        "/charts/generate",
        json={
            **_SAMPLE,
            "month": 2,
            "day": 30,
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


def test_cache_key_includes_birth_and_school() -> None:
    """AC: Redis cache key uses normalized birth inputs + school settings."""
    birth = _birth()
    key_a = chart_cache_key(birth, sihua_school="zhongzhou")
    key_b = chart_cache_key(birth, sihua_school="sanhe")
    key_c = chart_cache_key(_birth(hour=15), sihua_school="zhongzhou")
    assert key_a.startswith("ns:chart:v1:")
    assert key_a != key_b
    assert key_a != key_c
    # Lat/lng rounding: tiny float noise must not change the key.
    noisy = _birth(latitude=25.0330004, longitude=121.5654001)
    assert chart_cache_key(noisy, sihua_school="zhongzhou") == key_a
    parts = normalize_birth_cache_parts(birth, sihua_school="zhongzhou")
    assert parts["sihua_school"] == "zhongzhou"
    assert parts["timezone_name"] == "Asia/Taipei"


def test_redis_cache_hit_miss_headers() -> None:
    """AC: cache by birth+school; second call is a HIT."""
    mem = MemoryChartCache()
    set_chart_cache_for_tests(mem)
    client = TestClient(create_app())

    cold = client.post("/charts/generate", json=_SAMPLE)
    assert cold.status_code == 200, cold.text
    assert cold.headers.get("X-Cache") == "MISS"
    body_cold = cold.json()

    warm = client.post("/charts/generate", json=_SAMPLE)
    assert warm.status_code == 200, warm.text
    assert warm.headers.get("X-Cache") == "HIT"
    assert warm.json() == body_cold

    # Different birth hour → different cache entry (MISS again).
    other = client.post(
        "/charts/generate",
        json={**_SAMPLE, "hour": 10},
    )
    assert other.status_code == 200, other.text
    assert other.headers.get("X-Cache") == "MISS"


def test_set_get_cached_chart_roundtrip() -> None:
    mem = MemoryChartCache()
    set_chart_cache_for_tests(mem)
    birth = _birth()
    payload = generate_dual_chart(birth, sihua_school="zhongzhou")
    set_cached_chart(birth, sihua_school="zhongzhou", payload=payload)
    loaded = get_cached_chart(birth, sihua_school="zhongzhou")
    assert loaded == payload
    assert get_cached_chart(birth, sihua_school="sanhe") is None


def test_openapi_publishes_chart_schemas() -> None:
    """AC: OpenAPI schema published for unified chart endpoint."""
    client = TestClient(create_app())
    response = client.get("/openapi.json")
    assert response.status_code == 200
    spec = response.json()
    paths = spec["paths"]
    assert "/charts/generate" in paths
    post = paths["/charts/generate"]["post"]
    assert "ChartGenerateRequest" in str(post.get("requestBody", {})) or any(
        "ChartGenerateRequest" in str(v)
        for v in spec.get("components", {}).get("schemas", {})
    )
    schemas = spec["components"]["schemas"]
    assert "ChartGenerateRequest" in schemas
    assert "ChartGenerateResponse" in schemas
    assert "ChartIdentitySummary" in schemas
    identity = schemas["ChartIdentitySummary"]["properties"]
    assert "day_master" in identity
    assert "ming_gong_stars" in identity
    assert "summary" in identity


def test_latency_targets_documented() -> None:
    """AC: Latency target documented for cached vs cold."""
    text = LATENCY_DOC.read_text(encoding="utf-8")
    assert "50 ms" in text or "≤ 50" in text
    assert "500 ms" in text or "≤ 500" in text
    assert "Cached" in text or "HIT" in text
    assert "Cold" in text or "MISS" in text
    assert "sihua_school" in text
