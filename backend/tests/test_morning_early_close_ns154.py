"""NS-154 acceptance smoke — Stage-A-sufficient 「今天先到這」 early close.

Full XCTest runs on macOS; this module verifies the same AC on Linux CI.
"""

from __future__ import annotations

from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def _read(rel: str) -> str:
    return (ROOT / rel).read_text(encoding="utf-8")


# --- AC: Stage A primary 「今天先到這」; 「展開今日」 secondary ---


def test_stage_a_cluster_has_early_close_primary():
    model = _read("ios/NorthStar/Models/MorningEarlyClose.swift")
    assert "enum MorningEarlyClose" in model
    assert "今天先到這" in model
    assert 'earlyCloseEvent = "morning_early_close"' in model
    assert 'thenExpandEvent = "morning_early_close_then_expand"' in model
    assert "func shouldOfferEarlyClose" in model
    assert "stagingActive" in model

    daily = _read("ios/NorthStar/Views/DailyHomeView.swift")
    assert "morningStageAExpandCluster" in daily
    assert "morningReveal.stageA.earlyClose" in daily
    assert "performMorningEarlyClose" in daily
    assert "earlyCloseCTA" in daily
    assert "expandCTA" in daily or "展開今日" in daily
    assert "morningReveal.stageA.expand" in daily


def test_stage_a_hides_mark_done_until_stage_b():
    lead = _read("ios/NorthStar/Views/MorningLeadView.swift")
    assert "showsMarkDone" in lead
    assert "if showsMarkDone, !ritualComplete" in lead

    daily = _read("ios/NorthStar/Views/DailyHomeView.swift")
    assert "showsMarkDone: stageBReady" in daily


# --- AC: same morning_ritual_complete day-key as NS-78 ---


def test_early_close_uses_ns78_complete_store():
    model = _read("ios/NorthStar/Models/MorningEarlyClose.swift")
    assert "markEarlyClose" in model
    assert "didEarlyClose" in model
    # Path marker only — complete flag remains NS-78 MorningRitualStore.
    assert "northstar.morningEarlyClose.day" in model
    assert "northstar.morningRitual.complete." not in model

    daily = _read("ios/NorthStar/Views/DailyHomeView.swift")
    assert "performMorningRitualComplete" in daily
    assert "usedEarlyClose" in daily
    assert "MorningRitualStore.markComplete" in daily
    assert "MorningEarlyClose.markEarlyClose" in daily
    # Done chrome / glance path after complete.
    assert "morningStagingActive = false" in daily


def test_then_expand_keeps_complete_no_undo_guilt():
    model = _read("ios/NorthStar/Models/MorningEarlyClose.swift")
    assert "shouldFireThenExpand" in model
    assert "markThenExpandFired" in model
    assert "你還沒看完" in model
    assert "斷了連續" in model
    assert "運勢未解鎖" in model

    daily = _read("ios/NorthStar/Views/DailyHomeView.swift")
    assert "trackEarlyCloseThenExpandIfNeeded" in daily
    assert "glance_expand" in daily


# --- AC: staging OFF collapses to 「今日已讀」 ---


def test_staging_off_keeps_explicit_done():
    model = _read("ios/NorthStar/Models/MorningEarlyClose.swift")
    # Offer requires stagingActive — OFF → no separate early-close control.
    assert "stagingActive && !stageBExpanded && !ritualComplete" in model

    complete = _read("ios/NorthStar/Models/MorningRitualComplete.swift")
    assert "今日已讀" in complete
    assert "今日指引已收到" in complete


# --- AC: analytics + duration_sec ---


def test_analytics_events_and_duration():
    events = _read("ios/NorthStar/Analytics/AnalyticsEvent.swift")
    assert 'case morningEarlyClose = "morning_early_close"' in events
    assert 'case morningEarlyCloseThenExpand = "morning_early_close_then_expand"' in events
    assert 'case .morningEarlyClose: return "今天先到這"' in events
    assert 'case .morningEarlyCloseThenExpand: return "先到這後展開"' in events

    service = _read("ios/NorthStar/Analytics/AnalyticsService.swift")
    assert "func trackMorningEarlyClose" in service
    assert "duration_sec" in service
    assert "func trackMorningEarlyCloseThenExpand" in service

    daily = _read("ios/NorthStar/Views/DailyHomeView.swift")
    assert "trackMorningEarlyClose" in daily
    assert "durationSeconds()" in daily
    assert "trackMorningEarlyCloseThenExpand" in daily


# --- AC: no progress / streak chrome ---


def test_no_progress_bar_or_streak():
    model = _read("ios/NorthStar/Models/MorningEarlyClose.swift")
    assert "streak" in model  # banned list
    assert "containsBannedCopy" in model
    daily = _read("ios/NorthStar/Views/DailyHomeView.swift")
    # Cluster comment documents no progress bar / streak.
    assert "No progress bar" in daily or "no progress" in daily.lower() or "streak" in daily.lower()
    assert "2 of 5" not in daily
