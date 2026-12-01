"""NS-126 acceptance smoke — morning cue stack 「接在…之後」 (habit anchor).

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


# --- AC: optional cue presets + free-text ≤12; default unset ---


def test_presets_and_default_unset():
    model = _read("ios/NorthStar/Models/MorningStackCue.swift")
    assert "enum MorningStackCuePreset" in model
    assert "喝完水後" in model
    assert "咖啡後" in model
    assert "出門前" in model
    assert "梳洗後" in model
    assert "maxFreeTextLength = 12" in model
    assert 'storageKey = "morning_stack_cue"' in model
    assert "static func load" in model
    assert "static func clear" in model


# --- AC: Home shows 「接在{cue}之後」 when set; unset = no placeholder ---


def test_home_cta_cue_line_optional():
    cta = _read("ios/NorthStar/Views/MorningRitualCTA.swift")
    assert "cueLine" in cta
    assert "morningRitual.cueLine" in cta

    home = _read("ios/NorthStar/Views/ChartHomeView.swift")
    assert "MorningStackCue.homeLine" in home
    assert "trackMorningCueHomeTap" in home
    assert "MorningRitualModel.dailyDeepLink" in home

    model = _read("ios/NorthStar/Models/MorningStackCue.swift")
    assert r"接在\(cue)之後 · 今日指引" in model
    assert "homeLine" in model


# --- AC: not a push schedule / quiet hours / streak ---


def test_cue_not_coupled_to_push():
    model = _read("ios/NorthStar/Models/MorningStackCue.swift")
    assert "bannedCopyFragments" in model
    assert "你必須" in model
    assert "別忘了連續" in model
    # Push cadence settings must not import / reference MorningStackCue.
    push = _read("ios/NorthStar/Services/PushCadenceSettings.swift")
    assert "MorningStackCue" not in push
    scheduler = _read("ios/NorthStar/Services/DailyReminderScheduler.swift")
    assert "MorningStackCue" not in scheduler

    # Live sheet body must not use guilt phrases as UX (ban list comments excluded).
    sheet = _code_lines(_read("ios/NorthStar/Views/MorningStackCueSheet.swift"))
    assert "先不用" in _read("ios/NorthStar/Views/MorningStackCueSheet.swift")
    assert "你必須" not in sheet
    assert "別忘了連續" not in sheet


# --- AC: first offer after NS-78; Settings 晨間儀式 edit/clear ---


def test_soft_offer_and_settings_editor():
    daily = _read("ios/NorthStar/Views/DailyHomeView.swift")
    assert "considerMorningStackCueOffer" in daily
    assert "MorningStackCueSheet" in daily
    assert "markEverCompleted" in daily
    assert "先不用" in _read("ios/NorthStar/Models/MorningStackCue.swift")

    profile = _read("ios/NorthStar/Views/ProfileView.swift")
    assert "MorningStackCue.Copy.settingsTitleZh" in profile
    assert "MorningStackCueEditor" in profile
    assert "trackMorningCueSet" in profile
    assert "trackMorningCueCleared" in profile

    model = _read("ios/NorthStar/Models/MorningStackCue.swift")
    assert 'settingsTitleZh = "晨間儀式"' in model

    editor = _read("ios/NorthStar/Views/MorningStackCueEditor.swift")
    assert "MorningStackCueChipRow" in editor
    assert "MorningStackCue.Copy.clearZh" in editor
    assert 'clearZh = "清除提示"' in model
    assert 'clearEn = "Clear cue"' in model


# --- AC: analytics outside coreFunnel; no raw free-text ---


def test_analytics_morning_cue_events():
    events = _read("ios/NorthStar/Analytics/AnalyticsEvent.swift")
    assert 'case morningCueSet = "morning_cue_set"' in events
    assert 'case morningCueCleared = "morning_cue_cleared"' in events
    assert 'case morningCueHomeTap = "morning_cue_home_tap"' in events
    # Outside coreFunnel list.
    core = events.split("static let coreFunnel")[1].split("]")[0]
    assert "morningCueSet" not in core
    assert "morningCueCleared" not in core
    assert "morningCueHomeTap" not in core

    service = _read("ios/NorthStar/Analytics/AnalyticsService.swift")
    assert "trackMorningCueSet" in service
    assert "trackMorningCueCleared" in service
    assert "trackMorningCueHomeTap" in service
    assert "MorningStackCue.analyticsProps" in service

    model = _read("ios/NorthStar/Models/MorningStackCue.swift")
    assert "cue_hash" in model
    assert "cue_len" in model
    assert "shortHash" in model
