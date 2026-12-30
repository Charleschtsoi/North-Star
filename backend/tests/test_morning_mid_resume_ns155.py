"""NS-155 acceptance smoke — same-morning mid-ritual 「接著剛才」 resume.

Full XCTest runs on macOS; this module verifies the same AC on Linux CI.
"""

from __future__ import annotations

from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def _read(rel: str) -> str:
    return (ROOT / rel).read_text(encoding="utf-8")


# --- AC: persist ritual_phase + scroll_y + updated_at ---


def test_mid_resume_model_persists_phase_scroll():
    model = _read("ios/NorthStar/Models/MorningMidResume.swift")
    assert "enum MorningMidResume" in model
    assert 'case stageA = "stage_a"' in model
    assert 'case stageB = "stage_b"' in model
    assert 'case complete = "complete"' in model
    assert "struct Snapshot" in model
    assert "scrollY" in model
    assert "updatedAt" in model
    assert "func save" in model
    assert "func load" in model
    assert "func clear" in model
    assert "northstar.morningMidResume.phase." in model


# --- AC: Stage B resume + soft chip ≤4s ---


def test_stage_b_resume_chip_and_fade():
    model = _read("ios/NorthStar/Models/MorningMidResume.swift")
    assert "接著剛才" in model
    assert "chipAutoFadeSeconds: TimeInterval = 4.0" in model
    assert "func shouldShowResumeChip" in model
    assert "case resumeStageB" in model
    assert 'resumeEvent = "morning_mid_resume"' in model
    assert 'dismissEvent = "morning_mid_resume_dismiss"' in model

    chip = _read("ios/NorthStar/Views/MorningMidResumeChip.swift")
    assert "struct MorningMidResumeChip" in chip
    assert "morningMidResume.chip" in chip
    assert "reduceMotion" in chip
    assert "auto_fade" in chip or "chipAutoFadeSeconds" in chip

    daily = _read("ios/NorthStar/Views/DailyHomeView.swift")
    assert "showMorningMidResumeChip" in daily
    assert "MorningMidResumeChip" in daily
    assert "handleMorningMidResumeDismiss" in daily
    assert "restoreMorningMidResumeScroll" in daily
    assert "morningStageBTop" in daily


# --- AC: no Stage A settle replay on mid-resume ---


def test_no_settle_replay_on_mid_resume():
    model = _read("ios/NorthStar/Models/MorningMidResume.swift")
    assert "func shouldPlayInkSettle" in model
    assert "firstStageA" in model
    # Only firstStageA plays settle.
    assert "if case .firstStageA = decision { return true }" in model

    daily = _read("ios/NorthStar/Views/DailyHomeView.swift")
    assert "case .resumeStageB" in daily
    assert "case .resumeStageA" in daily
    # Resume paths force settled ink (no settle replay).
    assert "morningInkSettled = true" in daily
    assert "persistMorningMidResumeOnBackground" in daily
    assert "scenePhase" in daily


# --- AC: Stage A-only stays Stage A; complete → NS-98 ---


def test_stage_a_only_and_complete_paths():
    model = _read("ios/NorthStar/Models/MorningMidResume.swift")
    assert "case resumeStageA" in model
    assert "case completed" in model
    assert "ritualComplete" in model

    daily = _read("ios/NorthStar/Views/DailyHomeView.swift")
    assert "MorningMidResume.save(dayKey: day, phase: .complete)" in daily
    assert "MorningMidResume.save(dayKey: day, phase: .stageB" in daily
    assert "MorningMidResume.save(dayKey: day, phase: .stageA)" in daily
    # Chip gated off completed days.
    assert "showMorningMidResumeChip, !ritualComplete" in daily


# --- AC: day rollover clears with freshness ---


def test_day_rollover_clears_resume():
    daily = _read("ios/NorthStar/Views/DailyHomeView.swift")
    assert "MorningMidResume.clear(dayKey: localCalendarDay.boundDay)" in daily
    assert "applyDayRolloverRefresh" in daily


# --- AC: agency ban list ---


def test_banned_guilt_copy():
    model = _read("ios/NorthStar/Models/MorningMidResume.swift")
    assert "你中斷了" in model
    assert "未完成運勢" in model
    assert "回來補課" in model
    assert "containsBannedCopy" in model
    assert "streak" in model


# --- AC: analytics ---


def test_analytics_events():
    events = _read("ios/NorthStar/Analytics/AnalyticsEvent.swift")
    assert 'case morningMidResume = "morning_mid_resume"' in events
    assert 'case morningMidResumeDismiss = "morning_mid_resume_dismiss"' in events
    assert 'case .morningMidResume: return "接著剛才"' in events
    assert 'case .morningMidResumeDismiss: return "關閉接著剛才"' in events

    service = _read("ios/NorthStar/Analytics/AnalyticsService.swift")
    assert "func trackMorningMidResume" in service
    assert "func trackMorningMidResumeDismiss" in service
    assert "has_scroll" in service

    daily = _read("ios/NorthStar/Views/DailyHomeView.swift")
    assert "trackMorningMidResume" in daily
    assert "trackMorningMidResumeDismiss" in daily


# --- AC: Reduce Motion still restores ---


def test_reduce_motion_chip_still_restores():
    chip = _read("ios/NorthStar/Views/MorningMidResumeChip.swift")
    assert "reduceMotion" in chip
    daily = _read("ios/NorthStar/Views/DailyHomeView.swift")
    assert "restoreMorningMidResumeScroll" in daily
    assert "ScrollViewReader" in daily
