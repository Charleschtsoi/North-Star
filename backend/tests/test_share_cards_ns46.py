"""NS-46 — Shareable IG Stories cards (Phase 2).

Acceptance criteria:
  AC1: Generate dark share card image (S3)
  AC2: Native share sheet
  AC3: Stories-friendly aspect ratio
  AC4: No PII beyond chosen display name
"""

from __future__ import annotations

import io
import struct
from pathlib import Path
from uuid import UUID

import pytest
from fastapi.testclient import TestClient
from PIL import Image

from app.main import create_app
from app.services.share_card import (
    STORIES_ASPECT_FLOAT,
    STORIES_ASPECT_RATIO,
    STORIES_HEIGHT,
    STORIES_WIDTH,
    ShareCardPIIError,
    build_payload,
    generate_and_store_share_card,
    render_share_card_png,
    sanitize_display_name,
)
from app.services.share_storage import (
    MemoryShareStorage,
    get_memory_object,
    reset_share_storage,
    set_share_storage,
)

REPO_ROOT = Path(__file__).resolve().parents[2]
IOS = REPO_ROOT / "ios" / "NorthStar"
IOS_TESTS = REPO_ROOT / "ios" / "NorthStarTests"


@pytest.fixture(autouse=True)
def _reset_storage():
    reset_share_storage()
    set_share_storage(MemoryShareStorage())
    yield
    reset_share_storage()


@pytest.fixture
def client() -> TestClient:
    return TestClient(create_app())


def _login(client: TestClient, sub: str = "ns46-user") -> tuple[str, UUID]:
    resp = client.post(
        "/auth/apple",
        json={"identity_token": f"mock.{sub}.{sub}@privaterelay.appleid.com"},
    )
    assert resp.status_code == 200, resp.text
    body = resp.json()
    return body["access_token"], UUID(body["user"]["id"])


def _auth(token: str) -> dict[str, str]:
    return {"Authorization": f"Bearer {token}"}


def _png_size(data: bytes) -> tuple[int, int]:
    assert data[:8] == b"\x89PNG\r\n\x1a\n"
    # IHDR width/height at bytes 16..24
    w, h = struct.unpack(">II", data[16:24])
    return int(w), int(h)


# --- AC3: Stories-friendly aspect ratio ---


class TestStoriesAspectRatio:
    def test_constants_are_9_16(self):
        assert STORIES_WIDTH == 1080
        assert STORIES_HEIGHT == 1920
        assert STORIES_ASPECT_RATIO == "9:16"
        assert abs(STORIES_ASPECT_FLOAT - 9 / 16) < 1e-9

    def test_rendered_png_is_9_16(self):
        payload = build_payload(
            display_name="阿明",
            headline="今天先別急著說服別人",
            body="壬水遇貪狼：選一個方向就好。",
            identity_line="壬水 · 紫微天府",
        )
        png = render_share_card_png(payload)
        w, h = _png_size(png)
        assert (w, h) == (1080, 1920)
        assert abs(w / h - 9 / 16) < 1e-9

    def test_image_is_dark_dominant(self):
        payload = build_payload(
            display_name="北辰旅人",
            headline="今日一句",
            body="把注意力收回來。",
        )
        png = render_share_card_png(payload)
        img = Image.open(io.BytesIO(png)).convert("RGB")
        # Sample center pixel — ink background
        r, g, b = img.getpixel((540, 960))
        assert r < 40 and g < 40 and b < 40


# --- AC1: Generate dark share card image (S3) ---


class TestGenerateAndStore:
    def test_memory_backend_stores_png(self):
        payload = build_payload(
            display_name="阿明",
            headline="今日焦點",
            body="適合向內探索。",
            card_kind="daily",
        )
        result = generate_and_store_share_card(payload, user_key="user-1")
        assert result.aspect_ratio == "9:16"
        assert result.width == 1080
        assert result.height == 1920
        assert result.storage_backend == "memory"
        assert result.s3_key.startswith("share-cards/")
        assert result.s3_key.endswith(".png")
        stored = get_memory_object(result.s3_key)
        assert stored is not None
        assert stored[:8] == b"\x89PNG\r\n\x1a\n"

    def test_api_returns_s3_key_and_url(self, client: TestClient):
        token, _ = _login(client)
        resp = client.post(
            "/share/cards",
            headers=_auth(token),
            json={
                "display_name": "阿明",
                "headline": "今天廉貞化忌，先別硬談感情。",
                "body": "把話說短一點，把心放慢一點。",
                "identity_line": "壬水 · 紫微天府",
                "card_kind": "daily",
            },
        )
        assert resp.status_code == 200, resp.text
        body = resp.json()
        assert body["aspect_ratio"] == "9:16"
        assert body["width"] == 1080
        assert body["height"] == 1920
        assert "share-cards/" in body["s3_key"]
        assert body["image_url"]
        assert body["storage_backend"] in {"memory", "local", "s3"}
        assert body["display_name"] == "阿明"
        assert get_memory_object(body["s3_key"]) is not None

    def test_requires_auth(self, client: TestClient):
        resp = client.post(
            "/share/cards",
            json={"headline": "hi", "body": "x"},
        )
        assert resp.status_code in {401, 403}


# --- AC4: No PII beyond chosen display name ---


class TestNoPII:
    def test_rejects_email_in_display_name(self):
        with pytest.raises(ShareCardPIIError):
            sanitize_display_name("alex@example.com")

    def test_rejects_birth_fields_in_extra(self):
        with pytest.raises(ShareCardPIIError):
            build_payload(
                display_name="阿明",
                headline="今日",
                body="OK",
                forbidden_extra={"birth_date": "1992-07-18"},
            )

    def test_rejects_lat_lng_extra(self):
        with pytest.raises(ShareCardPIIError):
            build_payload(
                display_name="阿明",
                headline="今日",
                body="OK",
                forbidden_extra={"latitude": 22.3},
            )

    def test_api_rejects_pii_extra(self, client: TestClient):
        token, _ = _login(client)
        resp = client.post(
            "/share/cards",
            headers=_auth(token),
            json={
                "display_name": "阿明",
                "headline": "今日一句",
                "body": "安靜就好。",
                "extra": {"birth_city": "Hong Kong", "email": "a@b.com"},
            },
        )
        assert resp.status_code == 400
        assert resp.json()["detail"]["code"] == "share_card_pii_rejected"

    def test_png_bytes_exclude_birth_literals(self):
        payload = build_payload(
            display_name="阿明",
            headline="今日一句",
            body="把注意力收回來。",
            identity_line="壬水 · 紫微天府",
        )
        png = render_share_card_png(payload)
        # PNG may compress text; still ensure we never passed birth strings into payload.
        assert "1992" not in payload.to_public_dict().values().__repr__()
        public = payload.to_public_dict()
        assert "display_name" in public
        assert "headline" in public
        assert "body" in public
        assert "identity_line" in public
        assert "card_kind" in public
        assert "birth" not in str(public).lower()
        assert b"birth_date" not in png


# --- AC2: Native share sheet (iOS source contracts) ---


class TestNativeShareSheetIOS:
    def test_activity_share_sheet_uses_uiactivity(self):
        src = (IOS / "Views" / "ActivityShareSheet.swift").read_text(encoding="utf-8")
        assert "UIActivityViewController" in src
        assert "ActivityShareSheet" in src
        assert "ShareCardPreviewButton" in src

    def test_daily_home_wires_share_cta(self):
        src = (IOS / "Views" / "DailyHomeView.swift").read_text(encoding="utf-8")
        assert "ShareCardPreviewButton" in src or "shareSection" in src
        assert "分享到限時動態" in src or "分享今日" in src

    def test_share_card_service_opens_sheet(self):
        src = (IOS / "Services" / "ShareCardService.swift").read_text(encoding="utf-8")
        assert "showShareSheet" in src
        assert "shareDailyCard" in src
        assert "sanitizeDisplayName" in src

    def test_api_client_has_create_share_card(self):
        src = (IOS / "Networking" / "APIClient.swift").read_text(encoding="utf-8")
        assert "createShareCard" in src
        assert "share/cards" in src

    def test_layout_constants_match_backend(self):
        src = (IOS / "Models" / "ShareCardDTO.swift").read_text(encoding="utf-8")
        assert "1080" in src
        assert "1920" in src
        assert "9:16" in src
        assert "bannedPIIKeys" in src

    def test_xctest_file_exists(self):
        path = IOS_TESTS / "ShareCardTests.swift"
        assert path.is_file()
        text = path.read_text(encoding="utf-8")
        assert "ShareCardLayout" in text
        assert "UIActivityViewController" in text or "ActivityShareSheet" in text
        assert "9:16" in text or "aspectRatio" in text


# --- Infra alignment ---


def test_s3_infra_module_still_targets_share_assets():
    tf = (
        REPO_ROOT / "infra" / "terraform" / "modules" / "s3_cdn" / "main.tf"
    ).read_text(encoding="utf-8")
    assert "share-assets" in tf or "share_assets" in tf
    assert "share-cards" in tf or "share" in tf.lower()


def test_pillow_and_boto3_in_requirements():
    req = (REPO_ROOT / "backend" / "requirements.txt").read_text(encoding="utf-8")
    assert "Pillow" in req
    assert "boto3" in req
