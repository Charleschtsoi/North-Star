"""NS-145 acceptance smoke — private 「這句留下」 bookmark of 「今日一句」.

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


# --- AC: control labeled 「這句留下」 / 「已留下」 near 「今日一句」 ---


def test_control_labels_near_lead():
    model = _read("ios/NorthStar/Models/DailyLineBookmark.swift")
    assert 'keepZh = "這句留下"' in model
    assert 'keptZh = "已留下"' in model
    assert 'lineKey = "northstar.dailyLineBookmark.bookmarkedDailyLine"' in model
    assert 'dayKeyKey = "northstar.dailyLineBookmark.dayKey"' in model

    control = _read("ios/NorthStar/Views/DailyLineBookmarkControl.swift")
    assert "struct DailyLineBookmarkControl" in control
    assert "dailyLineBookmark.keep" in control
    assert "dailyLineBookmark.kept" in control
    assert "SoftPaywall" not in control
    assert "isPremium" not in control

    daily = _read("ios/NorthStar/Views/DailyHomeView.swift")
    assert "DailyLineBookmarkControl" in daily
    assert "dailyLineBookmark.surface.hero" in daily
    assert "handleDailyLineBookmarkToggle" in daily
    # Control sits in hero with 「今日一句」 headline (NS-99 first paint intact).
    assert "daily.insight.headline" in daily
    headline_idx = daily.index("daily.insight.headline")
    bookmark_idx = daily.index("dailyLineBookmark.surface.hero")
    assert headline_idx < bookmark_idx


# --- AC: toggle stores bookmarkedDailyLine + day-key; clear; max one/day ---


def test_store_set_clear_toggle_rollover():
    model = _read("ios/NorthStar/Models/DailyLineBookmark.swift")
    assert "func set(" in model
    assert "func toggle(" in model
    assert "func clear(" in model
    assert "func purgeIfRolledOver" in model
    assert "func isBookmarked" in model
    assert "func keptLine" in model
    assert "bookmarkedDailyLine" in model


# --- AC: private local; never auto-posts; never in 合盤 ---


def test_private_never_share_or_hepan():
    model = _read("ios/NorthStar/Models/DailyLineBookmark.swift")
    control = _read("ios/NorthStar/Views/DailyLineBookmarkControl.swift")
    crumb = control  # crumb lives in same file
    for src in (model, control, crumb):
        assert "ShareLink" not in src
        assert "UIActivityViewController" not in src
        assert "UNMutableNotificationContent" not in src

    # 合盤 surfaces must not import bookmark.
    match = _read("ios/NorthStar/Views/MatchHomeView.swift")
    assert "DailyLineBookmark" not in match

    soft = _read("ios/NorthStar/Views/DailySoftShareBar.swift")
    assert "DailyLineBookmark" not in soft


# --- AC: same-day glance shows kept line; not second Daily generation ---


def test_same_day_glance_kept_line():
    glance = _read("ios/NorthStar/Views/SameDayReopenGlanceView.swift")
    assert "keptDailyLine" in glance
    assert "sameDayGlance.keptLine" in glance
    assert "DailyLineBookmarkCrumb" in glance

    daily = _read("ios/NorthStar/Views/DailyHomeView.swift")
    assert "DailyLineBookmark.keptLine" in daily
    assert "handleDailyLineBookmarkReshown" in daily
    assert "onKeptLineAppeared" in daily

    model = _read("ios/NorthStar/Models/DailyLineBookmark.swift")
    assert "func shouldReshowOnGlance" in model
    assert "func markReshown" in model


# --- AC: no streak / XP / reopen FOMO ---


def test_no_streak_xp_fomo_copy():
    model = _read("ios/NorthStar/Models/DailyLineBookmark.swift")
    assert "bannedCopyFragments" in model
    for fragment in (
        "你沒留下昨天",
        "streak",
        "XP",
        "斷簽",
        "reopen your line",
        "you didn’t keep",
    ):
        assert fragment in model

    copy_block = model.split("enum Copy")[1].split("MARK: - Analytics")[0]
    for fragment in ("你沒留下昨天", "streak", "XP", "斷簽", "reopen your line"):
        assert fragment not in copy_block

    daily_code = _code_lines(_read("ios/NorthStar/Views/DailyHomeView.swift"))
    assert "你沒留下昨天" not in daily_code
    assert "reopen your line" not in daily_code


# --- AC: evening optional context; dismissible; ≠ NS-140 seed ---


def test_evening_context_distinct_from_seed():
    evening = _read("ios/NorthStar/Views/EveningWindDownCard.swift")
    assert "keptDailyLine" in evening
    assert "eveningWindDown.keptLine" in evening
    assert "onKeptLineDismiss" in evening
    assert "onMorningSeedSet" in evening
    # Seed field still present and separate.
    assert "eveningWindDown.morningSeedField" in evening
    kept_idx = evening.index("eveningWindDown.keptLine")
    seed_idx = evening.index("eveningWindDown.morningSeedField")
    assert kept_idx < seed_idx

    model = _read("ios/NorthStar/Models/DailyLineBookmark.swift")
    assert "func eveningContextLine" in model
    assert "func dismissEveningContext" in model
    assert 'eveningLabelZh = "你留下的一句"' in model


# --- AC: free tier fully available ---


def test_free_tier_no_paywall():
    control = _read("ios/NorthStar/Views/DailyLineBookmarkControl.swift")
    assert "SoftPaywall" not in control
    assert "isPremium" not in control
    assert "DailyRitualPaywall" not in control

    daily = _read("ios/NorthStar/Views/DailyHomeView.swift")
    # Bookmark toggle must not gate on entitlement.
    toggle_region = daily.split("handleDailyLineBookmarkToggle")[1].split(
        "handleDailyLineBookmarkReshown"
    )[0]
    assert "isPremium" not in toggle_region
    assert "SoftPaywall" not in toggle_region


# --- AC: analytics daily_line_bookmark_* ---


def test_analytics_events():
    events = _read("ios/NorthStar/Analytics/AnalyticsEvent.swift")
    assert 'case dailyLineBookmarkSet = "daily_line_bookmark_set"' in events
    assert 'case dailyLineBookmarkCleared = "daily_line_bookmark_cleared"' in events
    assert 'case dailyLineBookmarkReshown = "daily_line_bookmark_reshown"' in events
    assert 'case .dailyLineBookmarkSet: return "留下今日一句"' in events

    service = _read("ios/NorthStar/Analytics/AnalyticsService.swift")
    assert "func trackDailyLineBookmarkSet" in service
    assert "func trackDailyLineBookmarkCleared" in service
    assert "func trackDailyLineBookmarkReshown" in service
    assert "length_bucket" in _read("ios/NorthStar/Models/DailyLineBookmark.swift")

    # Outside coreFunnel list.
    core = events.split("static let coreFunnel")[1].split("var titleZh")[0]
    assert "dailyLineBookmarkSet" not in core
    assert "daily_line_bookmark_set" not in core
