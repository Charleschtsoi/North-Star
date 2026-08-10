from __future__ import annotations

import os
from pathlib import Path

import pytest
from fastapi.testclient import TestClient

# Ensure tests always load the committed example config.
REPO_ROOT = Path(__file__).resolve().parents[2]
os.environ.setdefault("APP_ENV", "dev")


@pytest.fixture()
def client(monkeypatch: pytest.MonkeyPatch) -> TestClient:
    monkeypatch.setenv("APP_ENV", "dev")
    from app.config import reset_settings_cache
    from app.main import create_app

    reset_settings_cache()
    return TestClient(create_app())


def test_health_returns_ok(client: TestClient) -> None:
    response = client.get("/health")
    assert response.status_code == 200
    payload = response.json()
    assert payload["status"] == "ok"
    assert payload["service"] == "NorthStar"
    assert payload["env"] == "dev"
    assert "timestamp" in payload
    assert payload["version"] == "0.1.0"


def test_ready_returns_ready(client: TestClient) -> None:
    response = client.get("/ready")
    assert response.status_code == 200
    assert response.json()["status"] == "ready"
