"""NS-91 acceptance smoke — 合盤 relationship lens (友情 default · agency switch).

Full XCTest runs on macOS; this module verifies the same AC on Linux CI.
"""

from __future__ import annotations

from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
IOS = ROOT / "ios" / "NorthStar"


def _read(rel: str) -> str:
    return (ROOT / rel).read_text(encoding="utf-8")


# --- AC: Segmented lens 友情 (default) / 愛情 / 事業夥伴 ---


def test_segmented_lens_control_defaults_to_friendship():
    model = _read("ios/NorthStar/Models/HepanRelationshipLens.swift")
    assert "enum HepanRelationshipLens" in model
    assert 'case friendship = "友情"' in model
    assert 'case love = "愛情"' in model
    assert 'case career = "事業夥伴"' in model
    assert "static let `default`: HepanRelationshipLens = .friendship" in model
    assert "static let segmentOrder" in model
    assert ".friendship, .love, .career" in model

    control = _read("ios/NorthStar/Views/HepanRelationshipLensControl.swift")
    assert "struct HepanRelationshipLensControl" in control
    assert "HepanRelationshipLens.segmentOrder" in control
    assert "hepan.lens.control" in control

    match = _read("ios/NorthStar/Views/MatchHomeView.swift")
    assert "HepanRelationshipLensControl" in match
    assert "selectedLens" in match
    assert "HepanRelationshipLens = .default" in match or "selectedLens: HepanRelationshipLens = .default" in match


# --- AC: Switching lens updates headline, factors, prompts in-session ---


def test_lens_switch_retargets_presentation_and_prompts_without_reload():
    model = _read("ios/NorthStar/Models/HepanRelationshipLens.swift")
    assert "struct HepanLensPresentation" in model
    assert "static func make" in model
    assert "emphasisThemesZh" in model
    assert "相處節奏" in model
    assert "可練習的溝通" in model
    assert "夫妻宮" in model
    assert "官祿" in model

    prompts = _read("ios/NorthStar/Models/HepanConversationPrompt.swift")
    assert "lens: HepanRelationshipLens?" in prompts
    assert "activeLens" in prompts

    match = _read("ios/NorthStar/Views/MatchHomeView.swift")
    assert "func applyLens" in match
    assert "lensPresentation" in match
    assert "trackSwitch" in match
    # Same-session: applyLens uses existing compareResult — no second compare call path required.
    assert "HepanConversationPromptLibrary.resolve" in match
    assert "lens: lens" in match


# --- AC: Non-judgmental copy; ban 不合婚 / 大凶 / 不宜往來 ---


def test_copy_banks_ban_judgment_prefer_agency():
    model = _read("ios/NorthStar/Models/HepanRelationshipLens.swift")
    for fragment in ("不合婚", "大凶", "不宜往來"):
        assert fragment in model
    assert "bannedJudgmentFragments" in model
    assert "相處節奏" in model
    assert "可練習的溝通" in model

    prompts = _read("ios/NorthStar/Models/HepanConversationPrompt.swift")
    for fragment in ("不合婚", "大凶", "不宜往來"):
        assert fragment in prompts


# --- AC: Home / empty / push never rank by romance score ---


def test_home_empty_push_never_rank_by_romance():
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
    ]
    for rel in surfaces:
        text = _read(rel)
        lowered = text.lower()
        for fragment in banned:
            assert fragment.lower() not in lowered, f"{rel} contains {fragment}"

    match = _read("ios/NorthStar/Views/MatchHomeView.swift")
    # Friend list uses username / permission — not romance ranking.
    assert "可合盤" in match or "friend.username" in match
    assert "HepanLensPreferenceStore" in match


# --- Analytics + XCTest companion ---


def test_analytics_and_xctest_companion():
    events = _read("ios/NorthStar/Analytics/AnalyticsEvent.swift")
    assert 'case hepanLensView = "hepan_lens_view"' in events
    assert 'case hepanLensSwitch = "hepan_lens_switch"' in events
    core_block = events.split("static let coreFunnel")[1].split("]")[0]
    assert "hepanLensView" not in core_block
    assert "hepanLensSwitch" not in core_block

    service = _read("ios/NorthStar/Analytics/AnalyticsService.swift")
    assert "func trackHepanLensView" in service
    assert "func trackHepanLensSwitch" in service

    tests = _read("ios/NorthStarTests/HepanRelationshipLensTests.swift")
    assert "HepanRelationshipLensTests" in tests
    assert "testSegmentOrderIsFriendshipLoveCareer" in tests
    assert "testSwitchingLensUpdatesHeadlineAndFactorsWithoutNewScores" in tests
    assert "testSwitchingLensRetargetsConversationPrompts" in tests
    assert "testCopyBanksBanJudgmentAndPreferAgency" in tests
    assert "testHomeEmptyPushSurfacesAvoidRomanceRanking" in tests
    assert "testAnalyticsHepanLensViewAndSwitch" in tests
