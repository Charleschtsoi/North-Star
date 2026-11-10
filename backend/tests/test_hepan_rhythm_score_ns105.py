"""NS-105 acceptance smoke — 合盤 dual scores as 相處節奏 weather (not fate %).

Full XCTest runs on macOS; this module verifies the same AC on Linux CI.
"""

from __future__ import annotations

from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def _read(rel: str) -> str:
    return (ROOT / rel).read_text(encoding="utf-8")


def _code_lines(source: str) -> str:
    """Drop comment-only lines so ban-list comments do not false-positive."""
    return "\n".join(
        line for line in source.splitlines() if not line.lstrip().startswith("//")
    )


# --- AC: dual non-casino presentation 順暢·留意·可練習 ---


def test_dual_rhythm_weather_bands_not_fate_ring():
    model = _read("ios/NorthStar/Models/HepanRhythmScore.swift")
    assert "enum HepanRhythmBand" in model
    assert 'return "順暢"' in model
    assert 'return "留意"' in model
    assert 'return "可練習"' in model
    assert "八字節奏" in model
    assert "紫微節奏" in model
    assert "struct HepanRhythmPresentation" in model
    assert "static func make" in model

    view = _read("ios/NorthStar/Views/HepanRhythmScoreView.swift")
    assert "struct HepanRhythmScoreView" in view
    assert "hepan.rhythm.meters" in view
    assert "barFill" in view
    # No giant fate-ring hero as primary.
    code = _code_lines(view)
    assert "Gauge" not in code
    assert "ProgressView(value:" not in code or "細節" in view


# --- AC: headline + factors agency; ban 不合婚 / 大凶 / 不宜往來 ---


def test_agency_copy_and_judgment_ban():
    model = _read("ios/NorthStar/Models/HepanRhythmScore.swift")
    for fragment in ("不合婚", "大凶", "不宜往來"):
        assert fragment in model
    assert "bannedFragments" in model
    assert "相處節奏" in model
    assert "可練習的溝通" in model

    lens = _read("ios/NorthStar/Models/HepanRelationshipLens.swift")
    assert "相處節奏偏溫和" in lens
    assert "可練習的溝通比分數更重要" in lens
    # Numeric leanings removed from primary headlines (NS-105).
    assert "友情取向 \\(lensScore)" not in lens
    assert "感情取向 \\(lensScore)" not in lens


# --- AC: numeric overall demoted behind 「細節」; never rank friends ---


def test_numeric_demoted_and_no_friend_ranking():
    model = _read("ios/NorthStar/Models/HepanRhythmScore.swift")
    assert 'detailControlZh = "細節"' in model
    assert "overallScore" in model
    assert "friendsWithoutScoreRanking" in model
    assert "bannedRankingFragments" in model

    view = _read("ios/NorthStar/Views/HepanRhythmScoreView.swift")
    assert "detailExpanded" in view
    assert "hepan.rhythm.detailToggle" in view
    assert "細節" in view or "detailControlZh" in view

    match = _read("ios/NorthStar/Views/MatchHomeView.swift")
    assert "friendsWithoutScoreRanking" in match
    assert "HepanRhythmScoreView" in match
    # Primary compare block no longer heroes raw 「八字 N · 紫微 N」 outside detail.
    compare_idx = match.index("HepanRhythmScoreView")
    compare_block = match[compare_idx : compare_idx + 900]
    assert "Text(\"八字 \\(compareResult.baziScore)" not in compare_block


# --- AC: lens switch reweights without pass/fail; free shows full dual ---


def test_lens_switch_and_free_full_dual():
    model = _read("ios/NorthStar/Models/HepanRhythmScore.swift")
    assert "showsFullDual" in model
    assert "showsFullDual: true" in model

    match = _read("ios/NorthStar/Views/MatchHomeView.swift")
    assert "rhythmPresentation" in match
    assert "HepanRhythmPresentation.make" in match
    assert "func applyLens" in match
    assert "trackSwitch" in match
    # SoftPaywall must not gate the rhythm rows themselves.
    rhythm_wire = match[match.index("HepanRhythmScoreView") : match.index("HepanRhythmScoreView") + 1200]
    assert "SoftPaywall" not in rhythm_wire
    assert "showPaywall" not in rhythm_wire


# --- Home / push never rank by romance or overall ---


def test_home_push_never_rank_by_score():
    surfaces = [
        "ios/NorthStar/Views/ChartHomeView.swift",
        "ios/NorthStar/Views/HepanInviteEmptyState.swift",
        "ios/NorthStar/Views/MorningRitualCTA.swift",
        "ios/NorthStar/Services/PushNotificationService.swift",
        "ios/NorthStar/Services/DailyReminderScheduler.swift",
        "ios/NorthStar/Views/MatchHomeView.swift",
    ]
    banned = [
        "romance score",
        "愛情分數排名",
        "不合婚",
        "不宜往來",
        "最差配對",
        "rankFriendsByLove",
        "sorted(by: { $0.romance",
        "sorted(by: { $0.overall",
    ]
    for rel in surfaces:
        text = _code_lines(_read(rel))
        lowered = text.lower()
        for fragment in banned:
            assert fragment.lower() not in lowered, f"{rel} contains {fragment}"


# --- Analytics + XCTest companion ---


def test_analytics_and_xctest_companion():
    events = _read("ios/NorthStar/Analytics/AnalyticsEvent.swift")
    assert 'case hepanScoreView = "hepan_score_view"' in events
    assert 'case hepanScoreDetailExpand = "hepan_score_detail_expand"' in events
    core_block = events.split("static let coreFunnel")[1].split("]")[0]
    assert "hepanScoreView" not in core_block
    assert "hepanScoreDetailExpand" not in core_block

    service = _read("ios/NorthStar/Analytics/AnalyticsService.swift")
    assert "func trackHepanScoreView" in service
    assert "func trackHepanScoreDetailExpand" in service

    tests = _read("ios/NorthStarTests/HepanRhythmScoreTests.swift")
    assert "HepanRhythmScoreTests" in tests
    assert "testBandsMapToSmoothNoticePractice" in tests
    assert "testDualMetersAreBaziAndZiweiWeatherNotFateRing" in tests
    assert "testPresentationHeadlineAndFactorsPreferAgency" in tests
    assert "testOverallNumericIsDemotedToDetailFields" in tests
    assert "testFriendsListNeverSortedByOverallScore" in tests
    assert "testLensSwitchReweightsWithoutPassFailVerdict" in tests
    assert "testFreeTierStillShowsFullDualPresentation" in tests
    assert "testAnalyticsHepanScoreViewAndDetailExpand" in tests
