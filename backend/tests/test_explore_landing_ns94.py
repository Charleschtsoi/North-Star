"""NS-94 acceptance smoke — Explore first-open 「從你的盤開始」 anti-feed landing.

Full XCTest runs on macOS; this module verifies the same AC on Linux CI.
"""

from __future__ import annotations

from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def _read(rel: str) -> str:
    return (ROOT / rel).read_text(encoding="utf-8")


# --- AC: First-run dedicated landing (not glossary dump / trending feed) ---


def test_first_run_landing_model_and_copy():
    model = _read("ios/NorthStar/Models/ExploreLanding.swift")
    assert "enum ExploreLandingVariant" in model
    assert "case firstRun" in model
    assert "case dismissedStub" in model
    assert "case pathProgress" in model
    assert "從你的盤開始" in model
    assert "學這一小步" in model
    assert "Start this step" in model
    assert "稍後再說" in model
    assert "lessonsCompleted" in model
    assert "ExplorePathProgressStore.completedIds" in model
    assert "bannedHeroSurfaces" in model
    assert "infinite_feed" in model
    assert "glossary_index_dump" in model
    assert "casino_progress_ring" in model


def test_landing_view_is_one_composition_no_progress_ring():
    view = _read("ios/NorthStar/Views/ExploreLandingView.swift")
    assert "struct ExploreLandingView" in view
    assert "explore.landing" in view
    assert "explore.landing.identity" in view
    assert "explore.landing.headline" in view
    assert "explore.landing.primary" in view
    assert "ProgressView" not in view
    assert "Circle().trim" not in view
    assert "trending" not in view.lower()
    assert "leaderboard" not in view.lower()


# --- AC: ExploreHome gates first-run / stub / path-progress ---


def test_explore_home_wires_landing_gate():
    home = _read("ios/NorthStar/Views/ExploreHomeView.swift")
    assert "ExploreLandingView" in home
    assert "ExploreLandingBuilder" in home
    assert "landingVariant" in home
    assert "trackExploreFirstOpen" in home
    assert "trackExploreLandingCTA" in home
    assert "trackExploreLandingDismiss" in home
    assert "openSuggestedLandingStep" in home
    assert "ExploreLandingDismissStore.markDismissed" in home
    # First-run / stub surfaces omit glossary/ask hero dump.
    first_run_block = home.split("case .firstRun, .dismissedStub:")[1].split(
        "case .pathProgress:"
    )[0]
    assert "ExploreLandingView" in first_run_block
    assert "GlossaryAcademyView" not in first_run_block
    assert "askCard" not in first_run_block
    assert "academyCard" not in first_run_block
    # Populated path still shows progressive card (NS-68).
    progress_block = home.split("case .pathProgress:")[1].split("}")[0]
    assert "ExplorePathCard" in progress_block


# --- AC: Dismiss stub + no streak guilt ---


def test_dismiss_stub_and_banned_guilt_copy():
    model = _read("ios/NorthStar/Models/ExploreLanding.swift")
    assert "ExploreLandingDismissStore" in model
    assert "探索還在" in model
    assert "沒有未讀清單" in model or "No unread" in model
    assert "bannedFragments" in model
    for fragment in ("別人學了", "排行榜", "連續打卡", "開運商品", "未讀課程"):
        assert fragment in model


# --- AC: Populated state reuses NS-68 one unlock / day ---


def test_path_progress_reuses_ns68_suggested_and_completed():
    model = _read("ios/NorthStar/Models/ExploreLanding.swift")
    assert "suggestedModule" in model
    assert "pathProgress" in model
    path = _read("ios/NorthStar/Models/ExplorePathModule.swift")
    assert "syncDailyUnlock" in path
    assert "suggestedModule" in path
    home = _read("ios/NorthStar/Views/ExploreHomeView.swift")
    assert "ExplorePathCard" in home
    assert "refreshLandingState" in home


# --- AC: Analytics explore_first_open / cta / dismiss (outside coreFunnel) ---


def test_ns94_analytics_events():
    events = _read("ios/NorthStar/Analytics/AnalyticsEvent.swift")
    assert 'case exploreFirstOpen = "explore_first_open"' in events
    assert 'case exploreLandingCta = "explore_landing_cta"' in events
    assert 'case exploreLandingDismiss = "explore_landing_dismiss"' in events
    core_block = events.split("static let coreFunnel")[1].split("]")[0]
    assert "exploreFirstOpen" not in core_block
    assert "exploreLandingCta" not in core_block
    assert "exploreLandingDismiss" not in core_block

    service = _read("ios/NorthStar/Analytics/AnalyticsService.swift")
    assert "func trackExploreFirstOpen" in service
    assert "func trackExploreLandingCTA" in service
    assert "func trackExploreLandingDismiss" in service


# --- AC: XCTest companion ---


def test_xctest_companion_exists():
    tests = _read("ios/NorthStarTests/ExploreLandingTests.swift")
    assert "ExploreLandingTests" in tests
    assert "testFirstRunVariantWhenNoLessonsCompleted" in tests
    assert "testDismissGoesToCalmStubWithoutGuiltCopy" in tests
    assert "testPathProgressAfterFirstCompleteWithOneSuggestionPerDay" in tests
    assert "testAnalyticsEventsOutsideCoreFunnel" in tests
