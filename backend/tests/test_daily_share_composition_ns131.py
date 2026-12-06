"""NS-131 acceptance smoke — Stories share composition 「只帶一句」.

Full XCTest runs on macOS; this module verifies the same AC on Linux CI.
"""

from __future__ import annotations

import io
import struct
from pathlib import Path

import pytest
from PIL import Image

from app.services.share_card import (
    COMPOSITION_TEMPLATE_SENTENCE_FIRST,
    ShareCardCompositionError,
    assert_composition_safe,
    build_payload,
    contains_banned_fragment,
    default_raster_hides_meters_and_ji,
    render_share_card_png,
)

ROOT = Path(__file__).resolve().parents[2]
IOS = ROOT / "ios" / "NorthStar"
IOS_TESTS = ROOT / "ios" / "NorthStarTests"


def _read(rel: str) -> str:
    return (ROOT / rel).read_text(encoding="utf-8")


def _code_lines(source: str) -> str:
    """Drop comment-only lines so ban-list comments do not false-positive."""
    return "\n".join(
        line for line in source.splitlines() if not line.lstrip().startswith("//")
    )


def _png_size(data: bytes) -> tuple[int, int]:
    assert data[:8] == b"\x89PNG\r\n\x1a\n"
    w, h = struct.unpack(">II", data[16:24])
    return int(w), int(h)


# --- AC: Default composition = sentence-first; meters / 忌 hidden ---


def test_model_and_toggle_copy_exist():
    model = _read("ios/NorthStar/Models/DailyShareComposition.swift")
    assert "enum DailyShareComposition" in model
    assert "sentence_first" in model
    assert 'weatherToggleZh = "附上今日氣象"' in model
    assert "agencyWeatherLabel" in model
    assert "defaultRasterHidesMetersAndJi" in model
    assert "daily_stories_share_render" in model
    assert "daily_stories_share_meter_opt_in" in model


def test_daily_home_wires_toggle_off_by_default():
    daily = _read("ios/NorthStar/Views/DailyHomeView.swift")
    assert "storiesIncludeWeather" in daily
    assert "DailyShareComposition.resolve" in daily
    assert "shareCard.weatherToggle" in daily
    assert "附上今日氣象" in daily or "weatherToggleZh" in daily
    # Default state is false
    assert "storiesIncludeWeather = false" in daily
    # No share-to-unlock / streak guilt in share section chrome
    share = daily[daily.index("private func shareSection") :]
    share = share[: share.index("private func morningRitualCompleteSection")]
    code = _code_lines(share)
    for banned in ("分享才能解鎖", "share to unlock", "share or lose", "斷簽"):
        assert banned not in code


def test_share_preview_uses_composition():
    preview = _read("ios/NorthStar/Views/ActivityShareSheet.swift")
    assert "DailyShareComposition.Payload" in preview
    assert "shareDailyComposition" in preview

    service = _read("ios/NorthStar/Services/ShareCardService.swift")
    assert "shareDailyComposition" in service
    assert "trackDailyStoriesShareRender" in service
    assert "trackDailyStoriesShareMeterOptIn" in service
    # Local fallback draws weather band, not meter bars
    assert "meter" not in _code_lines(service).lower() or "meters off" in service.lower()


# --- AC: Ban list on rasterized text ---


def test_ios_ban_list_covers_medical_fomo_marketplace_pii():
    model = _read("ios/NorthStar/Models/DailyShareComposition.swift")
    for banned in (
        "保證獲利",
        "治病",
        "會死",
        "再不看會",
        "分享才能解鎖",
        "算命師預約",
        "birth_date",
        "大凶",
        "beichen.app/premium",
        "今日可選",
        "今日緩一緩",
    ):
        assert banned in model


def test_backend_rejects_banned_composition():
    with pytest.raises(ShareCardCompositionError):
        build_payload(
            display_name="阿明",
            headline="再不看會錯過今日",
            body="",
        )
    with pytest.raises(ShareCardCompositionError):
        build_payload(
            display_name="阿明",
            headline="今天先別急",
            weather_label="事業 90% 大吉",
        )
    assert contains_banned_fragment("分享才能解鎖")
    assert contains_banned_fragment("beichen.app/premium")


# --- AC: Snapshot fixtures — default PNG has no meter glyphs / 忌 column ---


def test_default_png_snapshot_hides_meters_and_ji():
    payload = build_payload(
        display_name="阿明",
        headline="今天先別急著說服別人",
        body="",
        identity_line="壬水 · 紫微天府",
        weather_label="",
    )
    assert payload.weather_label == ""
    assert payload.body == ""
    assert payload.to_public_dict()["composition_template"] == COMPOSITION_TEMPLATE_SENTENCE_FIRST

    blob = payload.rasterized_text_blob()
    assert default_raster_hides_meters_and_ji(blob)
    assert "忌" not in blob or "忌" not in blob.split("今日指引")[0]
    assert "今日可選" not in blob
    assert "今日緩一緩" not in blob
    assert "%" not in blob
    assert not all(t in blob for t in ("事業", "感情", "體力", "心情"))

    png = render_share_card_png(payload)
    w, h = _png_size(png)
    assert (w, h) == (1080, 1920)
    # Dark ink canvas
    img = Image.open(io.BytesIO(png)).convert("RGB")
    r, g, b = img.getpixel((540, 960))
    assert r < 40 and g < 40 and b < 40
    # Compressed PNG should not embed 忌-list headers as plaintext chunks we care about
    assert "今日可選".encode("utf-8") not in png
    assert "今日緩一緩".encode("utf-8") not in png
    assert b"blur" not in png.lower()
    assert b"teaser" not in png.lower()


def test_optional_weather_band_renders_single_agency_label():
    payload = build_payload(
        display_name="阿明",
        headline="今天先別急著說服別人",
        identity_line="壬水 · 紫微天府",
        weather_label="感情 · 今日宜緩",
    )
    assert payload.weather_label == "感情 · 今日宜緩"
    blob = payload.rasterized_text_blob()
    assert "感情 · 今日宜緩" in blob
    assert "大吉" not in blob
    assert "大凶" not in blob
    assert "%" not in blob
    png = render_share_card_png(payload)
    assert _png_size(png) == (1080, 1920)


def test_meter_grid_dump_rejected():
    with pytest.raises(ShareCardCompositionError):
        assert_composition_safe("事業\n感情\n體力\n心情\n80%")


# --- AC: Analytics ---


def test_analytics_events_wired_outside_core_funnel():
    events = _read("ios/NorthStar/Analytics/AnalyticsEvent.swift")
    assert 'dailyStoriesShareRender = "daily_stories_share_render"' in events
    assert 'dailyStoriesShareMeterOptIn = "daily_stories_share_meter_opt_in"' in events
    # Not in coreFunnel list block
    core_start = events.index("static let coreFunnel")
    core_block = events[core_start : events.index("]", core_start)]
    assert "dailyStoriesShareRender" not in core_block
    assert "dailyStoriesShareMeterOptIn" not in core_block

    service = _read("ios/NorthStar/Analytics/AnalyticsService.swift")
    assert "trackDailyStoriesShareRender" in service
    assert "trackDailyStoriesShareMeterOptIn" in service


# --- AC: Stories delivery remains NS-46; composition ownership NS-131 ---


def test_soft_share_handoff_mentions_ns131():
    soft = _read("ios/NorthStar/Models/DailySoftShare.swift")
    assert "NS-131" in soft
    assert "DailyShareComposition" in soft


def test_xctest_file_exists():
    path = IOS_TESTS / "DailyShareCompositionTests.swift"
    assert path.is_file()
    text = path.read_text(encoding="utf-8")
    assert "DailyShareComposition" in text
    assert "daily_stories_share_render" in text
    assert "附上今日氣象" in text
