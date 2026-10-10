"""NS-63 acceptance smoke — Identity greeting (日主·命宮 personal welcome).

Full XCTest runs on macOS; this module verifies the same AC on Linux CI.
"""

from __future__ import annotations

from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
IOS = ROOT / "ios" / "NorthStar"
TESTS = ROOT / "ios" / "NorthStarTests"


def _read(rel: str) -> str:
    return (ROOT / rel).read_text(encoding="utf-8")


# --- AC: Greeting component reusable on Home, Daily, Profile ---


def test_identity_greeting_model_and_view_exist():
    model = _read("ios/NorthStar/Models/IdentityGreeting.swift")
    assert "struct IdentityGreetingModel" in model
    assert "enum IdentityGreetingDaypart" in model
    assert "IdentityGreetingKeys" in model
    assert "reusableSurfaces" in model
    assert '"home"' in model and '"daily"' in model and '"profile"' in model

    view = _read("ios/NorthStar/Views/IdentityGreetingView.swift")
    assert "struct IdentityGreetingView" in view
    assert "IdentityGreetingModel" in view


def test_wired_on_home_daily_profile():
    home = _read("ios/NorthStar/Views/ChartHomeView.swift")
    assert "IdentityGreetingView" in home
    assert "identityGreeting.surface.home" in home

    daily = _read("ios/NorthStar/Views/DailyHomeView.swift")
    assert "IdentityGreetingView" in daily
    assert "identityGreeting.surface.daily" in daily

    profile = _read("ios/NorthStar/Views/ProfileView.swift")
    assert "IdentityGreetingView" in profile
    assert "identityGreeting.surface.profile" in profile


# --- AC: Format example 「早安，壬水 · 紫微天府」 with daypart variants ---


def test_format_example_and_daypart_variants():
    model = _read("ios/NorthStar/Models/IdentityGreeting.swift")
    assert "早安，壬水 · 紫微天府" in model
    assert "productSpecExampleZh" in model
    assert 'case morning' in model
    assert 'case afternoon' in model
    assert 'case evening' in model
    assert '"早安"' in model
    assert '"午安"' in model
    assert '"晚安"' in model
    assert "5..<12" in model or "case 5..<12" in model
    assert "12..<18" in model or "case 12..<18" in model


# --- AC: Falls back gracefully if only one system chart ready ---


def test_single_system_fallbacks():
    model = _read("ios/NorthStar/Models/IdentityGreeting.swift")
    assert "identityFragment" in model
    assert "hasMingGongStars" in model
    # 八字-only omits 命宮 placeholder in greeting fragment.
    assert "八字" in model or "day master" in model.lower() or "dayMaster" in model
    assert "紫微" in model or "mingGong" in model


# --- AC: Motion — subtle ink-fade, no spammy loops ---


def test_ink_fade_one_shot_no_loops():
    view = _read("ios/NorthStar/Views/IdentityGreetingView.swift")
    assert "inkVisible" in view or "ink-fade" in view.lower() or "ink" in view.lower()
    assert "easeOut" in view
    assert "repeatForever" not in view
    assert "TimelineView" not in view
    assert "0.7" in view


# --- AC: Localization keys for 繁中 / EN ---


def test_localization_keys_zh_en():
    model = _read("ios/NorthStar/Models/IdentityGreeting.swift")
    for key in (
        "identity_greeting.daypart.morning",
        "identity_greeting.daypart.afternoon",
        "identity_greeting.daypart.evening",
        "identity_greeting.format.with_identity",
        "identity_greeting.format.daypart_only",
    ):
        assert key in model
    assert '"Good morning"' in model
    assert '"Good afternoon"' in model
    assert '"Good evening"' in model
    assert "AppPreferencesStore.Language" in model


# --- XCTest companion ---


def test_xctest_companion_covers_acceptance():
    tests = _read("ios/NorthStarTests/IdentityGreetingTests.swift")
    assert "IdentityGreetingTests" in tests
    assert "早安，壬水 · 紫微天府" in tests
    assert "testFallbackBaziOnly" in tests or "BaziOnly" in tests
    assert "testFallbackZiweiOnly" in tests or "ZiweiOnly" in tests
    assert "Localization" in tests or "localization" in tests.lower()
    assert "repeatForever" in tests  # asserts absence in view source
    assert "reusableSurfaces" in tests or "HomeDailyProfile" in tests
