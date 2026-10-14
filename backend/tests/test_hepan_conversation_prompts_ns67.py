"""NS-67 acceptance smoke — 合盤 relationship conversation starters.

Full XCTest runs on macOS; this module verifies the same AC on Linux CI.
"""

from __future__ import annotations

from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
IOS = ROOT / "ios" / "NorthStar"


def _read(rel: str) -> str:
    return (ROOT / rel).read_text(encoding="utf-8")


# --- AC: Compatibility detail shows 今日可聊 / dual-system prompts ---


def test_jin_ri_ke_liao_card_grounded_in_dual_overlap():
    model = _read("ios/NorthStar/Models/HepanConversationPrompt.swift")
    assert "今日可聊" in model
    assert "struct HepanConversationPromptBundle" in model
    assert "enum HepanConversationPromptLibrary" in model
    assert "func resolve" in model
    assert "baziScore" in model or "bazi" in model
    assert "ziweiScore" in model or "ziwei" in model
    assert "bannedRankingFragments" in model

    card = _read("ios/NorthStar/Views/HepanConversationPromptCard.swift")
    assert "struct HepanConversationPromptCard" in card
    assert "hepanPrompt.title" in card
    assert "今日可聊" in card or "HepanConversationPromptKeys.title" in card

    match = _read("ios/NorthStar/Views/MatchHomeView.swift")
    assert "HepanConversationPromptCard" in match
    assert "HepanConversationPromptLibrary.resolve" in match
    assert "conversationBundle" in match


# --- AC: Copy avoids ranking friends as bad matches in push/home ---


def test_no_bad_match_ranking_on_push_and_home():
    model = _read("ios/NorthStar/Models/HepanConversationPrompt.swift")
    for fragment in ("壞配", "差配", "bad match", "worst match", "配對失敗"):
        assert fragment in model  # documented in ban list

    surfaces = [
        "ios/NorthStar/Views/ChartHomeView.swift",
        "ios/NorthStar/Views/MorningRitualCTA.swift",
        "ios/NorthStar/Services/PushNotificationService.swift",
        "ios/NorthStar/Services/DailyReminderScheduler.swift",
    ]
    banned = ["壞配", "差配", "低配", "爛配", "bad match", "worst match", "配對失敗"]
    for rel in surfaces:
        text = _read(rel)
        lowered = text.lower()
        for fragment in banned:
            assert fragment.lower() not in lowered, f"{rel} contains ranking fragment {fragment}"


# --- AC: Share sheet can include prompt text (optional) ---


def test_share_sheet_includes_prompt_text():
    model = _read("ios/NorthStar/Models/HepanConversationPrompt.swift")
    assert "var shareText" in model
    assert "今日可聊" in model

    card = _read("ios/NorthStar/Views/HepanConversationPromptCard.swift")
    assert "ActivityShareSheet" in card
    assert "bundle.shareText" in card
    assert "hepanPrompt.share" in card
    assert "showShareSheet" in card


# --- Analytics + XCTest companion ---


def test_analytics_and_xctest_companion():
    events = _read("ios/NorthStar/Analytics/AnalyticsEvent.swift")
    assert 'case hepanPromptView = "hepan_prompt_view"' in events
    assert 'case hepanPromptShare = "hepan_prompt_share"' in events
    core_block = events.split("static let coreFunnel")[1].split("]")[0]
    assert "hepanPromptView" not in core_block
    assert "hepanPromptShare" not in core_block

    service = _read("ios/NorthStar/Analytics/AnalyticsService.swift")
    assert "func trackHepanPromptView" in service
    assert "func trackHepanPromptShare" in service

    tests = _read("ios/NorthStarTests/HepanConversationPromptTests.swift")
    assert "HepanConversationPromptTests" in tests
    assert "testBundleTitleIsJinRiKeLiao" in tests
    assert "testResolveReturnsOneOrTwoNonJudgmentalPrompts" in tests
    assert "testHomeAndPushSurfacesAvoidBadMatchRanking" in tests
    assert "testShareTextIncludesPromptsWithoutScores" in tests
    assert "testAnalyticsHepanPromptViewAndShare" in tests
