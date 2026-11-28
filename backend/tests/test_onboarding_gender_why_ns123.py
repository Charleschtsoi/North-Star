"""NS-123 acceptance smoke — Onboarding 「排盤用性別」 why-first + after birth date.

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


# --- AC: Birth date before gender ---


def test_step_order_date_before_gender():
    model = _read("ios/NorthStar/Models/OnboardingGenderWhy.swift")
    assert "birthDateStepIndex = 2" in model
    assert "onboardingStepIndex = 3" in model

    view = _read("ios/NorthStar/Views/OnboardingView.swift")
    assert "case 2: birthDateStep" in view
    assert "case 3: genderStep" in view
    # Comment documents NS-123 order.
    assert "2 Date · 3 Gender" in view or "Date · 3 Gender" in view
    # Old order must not remain as the live switch.
    assert "case 2: genderStep" not in view
    assert "case 3: birthDateStep" not in view


# --- AC: Why-first 「排盤用」 framing ---


def test_why_first_paipan_copy():
    model = _read("ios/NorthStar/Models/OnboardingGenderWhy.swift")
    assert 'titleZh = "排盤用性別"' in model
    assert "大運" in model
    assert "陰陽" in model or "排盤計算" in model
    assert "whyZh" in model
    assert "titleEn" in model and "whyEn" in model

    view = _read("ios/NorthStar/Views/OnboardingView.swift")
    assert "OnboardingGenderWhy.titleZh" in view
    assert "OnboardingGenderWhy.whyZh" in view
    view_code = _code_lines(view)
    assert "你的性別？" not in view_code
    assert "紫微大運方向需要。請擇一。" not in view_code


# --- AC: Engine female/male only; required with kind hint ---


def test_engine_values_and_validation():
    model = _read("ios/NorthStar/Models/OnboardingGenderWhy.swift")
    assert '"female"' in model and '"male"' in model
    assert "engineValues" in model
    assert "validationHintZh" in model
    assert "請先擇一" in model

    view = _read("ios/NorthStar/Views/OnboardingView.swift")
    assert "genderStepIndex" in view
    assert "OnboardingGenderWhy.validationHintZh" in view
    assert "isGenderSelected" in view
    # beginReveal still routes back to gender step (index 3).
    assert "step = genderStepIndex" in view


# --- AC: No OS / Apple / friends / paywall on gender step ---


def test_gender_step_no_permission_auth_paywall():
    view = _read("ios/NorthStar/Views/OnboardingView.swift")
    # Extract genderStep body roughly between private var genderStep and birthDateStep/birthTime.
    start = view.index("private var genderStep")
    end = view.index("private var birthDateStep") if "private var birthDateStep" in view else view.index(
        "private var birthTimeStep"
    )
    gender_block = _code_lines(view[start:end])
    assert "requestAuthorization" not in gender_block
    assert "SignInWithApple" not in gender_block
    assert "AuthSoftAsk" not in gender_block
    assert "SoftPaywall" not in gender_block
    assert "OnboardingFriendsTeaser" not in gender_block
    assert "UNUserNotificationCenter" not in gender_block


# --- AC: No marketing gender stereotypes ---


def test_no_gender_stereotypes_in_copy():
    model = _read("ios/NorthStar/Models/OnboardingGenderWhy.swift")
    for banned in (
        "女人運勢差",
        "男人比較旺",
        "選錯性別會毀",
        "性別決定命運",
        "錯性別毀一生",
    ):
        assert banned in model  # ban-list entry
    code = _code_lines(model)
    # Ban-list strings appear only inside bannedFragments array, not as user-facing title/why.
    # Title/why constants must stay clean — check the assigned literals.
    assert 'titleZh = "排盤用性別"' in model
    assert "女人運勢差" not in model.split("bannedFragments")[0]


# --- AC: Profile edit shares why-copy ---


def test_profile_edit_shares_why_copy():
    editor = _read("ios/NorthStar/Views/BirthDataEditorView.swift")
    assert "OnboardingGenderWhy.titleZh" in editor
    assert "OnboardingGenderWhy.whyZh" in editor
    assert "OnboardingGenderWhy.titleEn" in editor


# --- AC: Analytics ---


def test_gender_analytics_events():
    events = _read("ios/NorthStar/Analytics/AnalyticsEvent.swift")
    assert 'onboardingGenderShown = "onboarding_gender_shown"' in events
    assert 'onboardingGenderSelected = "onboarding_gender_selected"' in events
    assert "coreFunnel" in events
    # New events must not be in coreFunnel list body.
    funnel_start = events.index("static let coreFunnel")
    funnel_end = events.index("]", funnel_start)
    funnel = events[funnel_start:funnel_end]
    assert "onboardingGenderShown" not in funnel
    assert "onboardingGenderSelected" not in funnel

    service = _read("ios/NorthStar/Analytics/AnalyticsService.swift")
    assert "trackOnboardingGenderShown" in service
    assert "trackOnboardingGenderSelected" in service

    view = _read("ios/NorthStar/Views/OnboardingView.swift")
    assert "trackOnboardingGenderShown" in view
    assert "trackOnboardingGenderSelected" in view

    tests = _read("ios/NorthStarTests/AnalyticsTests.swift")
    assert "onboarding_gender_shown" in tests
    assert "onboarding_gender_selected" in tests

    unit = _read("ios/NorthStarTests/OnboardingGenderWhyTests.swift")
    assert "testStepOrderDateBeforeGender" in unit
    assert "testWhyFirstCopyUsesPaiPanFraming" in unit


# --- AC: VoiceOver / Reduce Motion OK ---


def test_accessibility_and_reduce_motion_hooks():
    view = _read("ios/NorthStar/Views/OnboardingView.swift")
    assert "accessibilityHint(OnboardingGenderWhy.whyZh)" in view or "accessibilityHint" in view
    assert "accessibilityLabel" in view
    assert "accessibilityReduceMotion" in view
    assert "onboarding.genderStep" in view
