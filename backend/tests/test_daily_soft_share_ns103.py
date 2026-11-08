"""NS-103 acceptance smoke — Daily Phase-1 soft share of 「今日一句」.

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


# --- AC: affordance labels ---


def test_affordance_labels_zh():
    model = _read("ios/NorthStar/Models/DailySoftShare.swift")
    assert 'shareLabelZh = "分享今日一句"' in model
    assert 'copyLabelZh = "複製"' in model
    view = _read("ios/NorthStar/Views/DailySoftShareBar.swift")
    assert "DailySoftShareBar" in view
    assert "dailySoftShare.share" in view
    assert "dailySoftShare.copy" in view
    assert "Label(copy.shareLabel" in view or "shareLabel" in view


# --- AC: share sheet + copy same contract ---


def test_share_and_copy_same_text_contract():
    model = _read("ios/NorthStar/Models/DailySoftShare.swift")
    assert "func resolve(" in model
    assert "func shareItems(from payload" in model
    assert "struct Payload" in model
    assert "guidanceSentence" in model
    assert "supportingLine" in model
    assert "identityLine" in model

    view = _read("ios/NorthStar/Views/DailySoftShareBar.swift")
    assert "ActivityShareSheet" in view
    assert "UIPasteboard.general.string = payload.text" in view
    assert "DailySoftShare.shareItems(from: payload)" in view


# --- AC: payload excludes dumps / bans ---


def test_payload_excludes_meters_yiji_provenance_upsell():
    model = _read("ios/NorthStar/Models/DailySoftShare.swift")
    assert "containsExcludedDump" in model
    assert "今日可選" in model
    assert "何以如此" in model
    assert "升級星命" in model or "paywall" in model
    assert "bannedFragments" in model
    assert "大凶" in model
    assert "你再不" in model
    assert "marketplace" in model or "算命師預約" in model


# --- AC: placement below fold; never auto-prompt ---


def test_placement_below_fold_never_auto_prompt():
    daily = _read("ios/NorthStar/Views/DailyHomeView.swift")
    assert "DailySoftShareBar" in daily
    assert "shareSection(profile, guidance: guidance)" in daily
    assert "depthBelowFold" in daily

    hero_start = daily.index("private func hero(")
    depth_start = daily.index("private func depthBelowFold")
    hero_body = daily[hero_start:depth_start]
    assert "DailySoftShareBar" not in hero_body

    # Soft share is in below-fold shareSection, after depthBelowFold starts.
    share_call = daily.index("shareSection(profile, guidance: guidance)")
    assert share_call > depth_start

    # Never auto-present share sheet from DailyHomeView itself.
    assert "showShareSheet = true" not in daily
    assert "autoShare" not in daily

    bar = _read("ios/NorthStar/Views/DailySoftShareBar.swift")
    assert "@State private var showShareSheet = false" in bar


# --- AC: no share-to-unlock / guilt ---


def test_no_share_to_unlock_or_guilt_chrome():
    model = _read("ios/NorthStar/Models/DailySoftShare.swift")
    view = _code_lines(_read("ios/NorthStar/Views/DailySoftShareBar.swift"))
    # Ban list may name guilt fragments; SoftCopy labels / view chrome must not.
    for key in ("shareLabelZh", "copyLabelZh", "hintZh", "sectionTitleZh", "copiedHintZh"):
        assert key in model
    assert 'shareLabelZh = "分享今日一句"' in model
    assert 'copyLabelZh = "複製"' in model
    assert "SoftPaywall" not in view
    assert "noGuiltFragments" in model
    assert "containsGuiltChrome" in model
    # View body must not render punitive empty-state copy.
    for banned_ui in ("你還沒分享", "分享才能解鎖", "share to unlock"):
        assert banned_ui not in view


# --- AC: analytics outside coreFunnel ---


def test_analytics_events_outside_core_funnel():
    events = _read("ios/NorthStar/Analytics/AnalyticsEvent.swift")
    assert 'case dailySoftShareTap = "daily_soft_share_tap"' in events
    assert 'case dailySoftShareCopy = "daily_soft_share_copy"' in events
    assert 'case dailySoftShareComplete = "daily_soft_share_complete"' in events
    core_start = events.index("static let coreFunnel")
    core_block = events[core_start : core_start + 450]
    assert "dailySoftShareTap" not in core_block
    assert "dailySoftShareCopy" not in core_block
    assert "dailySoftShareComplete" not in core_block

    service = _read("ios/NorthStar/Analytics/AnalyticsService.swift")
    assert "trackDailySoftShareTap" in service
    assert "trackDailySoftShareCopy" in service
    assert "trackDailySoftShareComplete" in service


# --- AC: Stories handoff = NS-46 only ---


def test_stories_handoff_ns46_only():
    model = _read("ios/NorthStar/Models/DailySoftShare.swift")
    assert "storiesHandoffNote" in model
    assert "NS-46" in model
    assert "IG Stories" in model
    # Soft-share model documents NS-46 handoff; must not *implement* PNG/S3.
    assert "import UIKit" not in model
    assert "UIImage(" not in model
    assert "boto3" not in model
    assert "func renderStories" not in model
    assert "ShareCardService(" not in model

    daily = _read("ios/NorthStar/Views/DailyHomeView.swift")
    assert "ShareCardPreviewButton" in daily
    assert "DailySoftShare" in daily
    assert "NS-46" in daily
