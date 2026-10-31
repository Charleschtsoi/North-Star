"""NS-95 acceptance smoke — Daily 「這是什麼」 term chips → finite Explore explain.

Full XCTest runs on macOS; this module verifies the same AC on Linux CI.
"""

from __future__ import annotations

import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def _read(rel: str) -> str:
    return (ROOT / rel).read_text(encoding="utf-8")


# --- AC: Daily insight marks known terms with chips (cap 3); prose readable ---


def test_term_chip_model_and_matcher_cap():
    model = _read("ios/NorthStar/Models/DailyTermChip.swift")
    assert "struct DailyTermChip" in model
    assert "struct DailyTermExplain" in model
    assert "enum DailyTermLibrary" in model
    assert "enum DailyTermChipMatcher" in model
    assert "maxChipsPerCard = 3" in model
    assert "maxExplainZhCharacters = 120" in model
    assert "func chips(" in model or "static func chips" in model


def test_chips_wired_under_daily_insight_prose():
    daily = _read("ios/NorthStar/Views/DailyHomeView.swift")
    assert "DailyTermChipRow" in daily
    assert "DailyTermLibrary.chips" in daily
    assert "daily.insight.headline" in daily
    assert "daily.insight.body" in daily
    assert "daily.insight.termChips" in daily
    assert "openTermExplain" in daily
    # Unmarked prose still rendered as plain Text (readable without taps).
    assert "Text(guidance.headline)" in daily
    assert "Text(guidance.body)" in daily


def test_chip_row_view_exists():
    row = _read("ios/NorthStar/Views/DailyTermChipRow.swift")
    assert "struct DailyTermChipRow" in row
    assert "dailyTerm.chipRow" in row
    assert "accessibilityLabel" in row
    assert "這是什麼" in row or "accessibilityChipLabel" in row


# --- AC: sheet title / ≤120 explain / 在你盤上 / learn-more CTA ---


def test_explain_sheet_contents_and_learn_more():
    sheet = _read("ios/NorthStar/Views/DailyTermExplainSheet.swift")
    assert "struct DailyTermExplainSheet" in sheet
    assert "dailyTerm.sheet.title" in sheet
    assert "dailyTerm.sheet.explain" in sheet
    assert "dailyTerm.sheet.grounding" in sheet
    assert "dailyTerm.sheet.dismiss" in sheet
    assert "dailyTerm.sheet.learnMore" in sheet
    assert "在你盤上" in sheet or "groundingLabel" in sheet

    model = _read("ios/NorthStar/Models/DailyTermChip.swift")
    assert 'learnMore: "學多一點"' in model or "學多一點" in model
    assert "Learn a bit more" in model
    assert "在你盤上" in model


def test_explain_bodies_within_120_and_no_banned_copy():
    model = _read("ios/NorthStar/Models/DailyTermChip.swift")
    assert "maxExplainZhCharacters = 120" in model
    bodies = re.findall(r'explainZh:\s*"([^"]+)"', model)
    # Also star tuple explains: ("紫微", "…", "…")
    star_bodies = re.findall(
        r'\("[\u4e00-\u9fff]+",\s*"([^"]+)",\s*\n\s*"',
        model,
    )
    all_bodies = bodies + star_bodies
    assert len(all_bodies) >= 10, f"expected curated explains, got {len(all_bodies)}"
    for body in all_bodies:
        assert len(body) <= 120, f"body len {len(body)}: {body[:40]}…"
        for banned in ("大凶", "倒霉", "保證發財", "開運商品", "包治"):
            assert banned not in body, f"banned {banned} in {body[:40]}"


# --- AC: missing stub; no auto-open / unread / first-sheet paywall ---


def test_missing_stub_and_finite_session_guards():
    model = _read("ios/NorthStar/Models/DailyTermChip.swift")
    assert "之後會補上" in model
    assert "missingStubZh" in model
    assert "isMissingStub" in model

    daily = _read("ios/NorthStar/Views/DailyHomeView.swift")
    # No auto-chain: only one activeTermExplain; dismiss clears it.
    assert "activeTermExplain" in daily
    assert "dismissTermExplainSheet" in daily
    assert "routeTermExplainToExplore" in daily
    assert "未讀" not in daily
    assert "5 unread" not in daily.lower()
    assert "Badge(" not in daily
    assert "redDot" not in daily and "red_dot" not in daily

    sheet = _read("ios/NorthStar/Views/DailyTermExplainSheet.swift")
    assert "SoftPaywall" not in sheet
    assert "Entitlement" not in sheet
    assert "isPremium" not in sheet
    assert "dailyTerm.sheet.freeExplain" in sheet


# --- AC: VoiceOver 「這是什麼：{term}」 ---


def test_voiceover_chip_announcement():
    model = _read("ios/NorthStar/Models/DailyTermChip.swift")
    assert 'a11yChipFormat: "這是什麼：%@"' in model or "這是什麼：%@" in model
    assert "accessibilityChipLabel" in model

    row = _read("ios/NorthStar/Views/DailyTermChipRow.swift")
    assert "DailyTermChipL10n.accessibilityChipLabel" in row
    assert "accessibilityAddTraits(.isButton)" in row


# --- AC: analytics daily_term_* outside coreFunnel ---


def test_ns95_analytics_events():
    events = _read("ios/NorthStar/Analytics/AnalyticsEvent.swift")
    assert 'case dailyTermChipTap = "daily_term_chip_tap"' in events
    assert 'case dailyTermSheetDismiss = "daily_term_sheet_dismiss"' in events
    assert 'case dailyTermToExplore = "daily_term_to_explore"' in events
    core_block = events.split("static let coreFunnel")[1].split("]")[0]
    assert "dailyTermChipTap" not in core_block
    assert "dailyTermSheetDismiss" not in core_block
    assert "dailyTermToExplore" not in core_block

    service = _read("ios/NorthStar/Analytics/AnalyticsService.swift")
    assert "func trackDailyTermChipTap" in service
    assert "func trackDailyTermSheetDismiss" in service
    assert "func trackDailyTermToExplore" in service


# --- AC: learn-more reuses NS-69 glossary_key routing ---


def test_learn_more_reuses_ns69_routing():
    daily = _read("ios/NorthStar/Views/DailyHomeView.swift")
    assert "chartExploreHandoff.openExploreFromChart" in daily
    assert "navigation.selectedTab = .explore" in daily
    assert "ChartExploreCatalog.term" in daily

    model = _read("ios/NorthStar/Models/DailyTermChip.swift")
    assert "exploreModuleId" in model
    assert "sihua_intro" in model
    assert "palace_roles" in model
    assert "glossaryKey" in model


# --- AC: XCTest companion ---


def test_xctest_companion_exists():
    tests = _read("ios/NorthStarTests/DailyTermChipTests.swift")
    assert "DailyTermChipTests" in tests
    assert "testMatcherCapsAtThreeAndPrefersLongerAliases" in tests
    assert "testExplainBodiesWithinBudgetAndNoBannedCopy" in tests
    assert "testMissingContentReturnsCalmStub" in tests
    assert "testAccessibilityChipLabelFormat" in tests
    assert "testAnalyticsEventsOutsideCoreFunnel" in tests
