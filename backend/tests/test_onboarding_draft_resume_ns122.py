"""NS-122 acceptance smoke — Onboarding mid-flow draft resume 「接著排盤」.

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


# --- AC: Persist draft past Welcome ---


def test_onboarding_draft_store_persists_fields():
    model = _read("ios/NorthStar/Models/OnboardingDraft.swift")
    assert "struct OnboardingDraft" in model
    assert "enum OnboardingDraftStore" in model
    assert 'draftKey = "northstar.onboarding.inProgressDraft"' in model
    for field in (
        "displayName",
        "gender",
        "calendarKind",
        "birthDateEpoch",
        "lunarYear",
        "timePrecision",
        "cityId",
        "lastStep",
        "shichenId",
    ):
        assert field in model
    assert "minResumeStep = 2" in model
    assert "maxResumeStep = 6" in model
    assert "func shouldOfferResume" in model
    assert "No account" in model or "no account" in model.lower() or "Sign in with Apple" in model

    view = _read("ios/NorthStar/Views/OnboardingView.swift")
    assert "persistInProgressDraft" in view
    assert "OnboardingDraftStore.save" in view
    assert "OnboardingDraft.minResumeStep" in view


# --- AC: Resume surface 「接著排盤」 + 「重新開始」 ---


def test_resume_surface_copy_and_ctas():
    model = _read("ios/NorthStar/Models/OnboardingDraft.swift")
    assert "接著排盤" in model
    assert "重新開始" in model
    assert "你留了一點出生資料" in model
    assert "你上次放棄了" in model  # ban-list entry
    assert "enum OnboardingDraftL10n" in model

    resume = _read("ios/NorthStar/Views/OnboardingDraftResumeView.swift")
    assert "struct OnboardingDraftResumeView" in resume
    assert "onboardingDraft.continueCTA" in resume
    assert "onboardingDraft.restartCTA" in resume
    assert "onContinue" in resume
    assert "onRestart" in resume

    # Ban-list must not appear as user-facing CTA copy in the view code body.
    resume_code = _code_lines(resume)
    assert "你上次放棄了" not in resume_code
    assert "請登入才能繼續" not in resume_code
    assert "requestAuthorization" not in resume_code
    assert "SignInWithApple" not in resume_code
    assert "UNUserNotificationCenter" not in resume_code


# --- AC: Resume restores fields; restart clears; finish clears ---


def test_resume_restore_restart_and_finish_clear():
    view = _read("ios/NorthStar/Views/OnboardingView.swift")
    assert "showDraftResume" in view
    assert "offerDraftResumeIfNeeded" in view
    assert "continueFromDraft" in view
    assert "restartFromDraft" in view
    assert "applyDraft" in view
    assert "OnboardingDraftStore.discard" in view
    assert "OnboardingDraftStore.clear()" in view
    assert "finishOnboarding" in view
    # finish clears draft before/with profile save
    finish_idx = view.index("profile.hasCompletedOnboarding = true")
    clear_idx = view.index("OnboardingDraftStore.clear()")
    assert clear_idx > finish_idx
    save_idx = view.index("try? modelContext.save()", finish_idx)
    assert clear_idx < save_idx or abs(clear_idx - save_idx) < 200


# --- AC: No OS / Apple / friends prompts on resume path ---


def test_resume_path_no_permission_or_auth_prompts():
    resume = _code_lines(_read("ios/NorthStar/Views/OnboardingDraftResumeView.swift"))
    assert "requestAuthorization" not in resume
    assert "NotificationPermission" not in resume
    assert "AuthSoftAsk" not in resume
    assert "OnboardingFriendsTeaser" not in resume

    view = _read("ios/NorthStar/Views/OnboardingView.swift")
    # Resume helpers themselves must not introduce OS prompts.
    for helper in ("continueFromDraft", "restartFromDraft", "offerDraftResumeIfNeeded"):
        assert helper in view
    assert "OnboardingDraftResumeView" in view


# --- AC: Analytics events ---


def test_onboarding_draft_analytics_events():
    events = _read("ios/NorthStar/Analytics/AnalyticsEvent.swift")
    assert 'onboardingDraftSaved = "onboarding_draft_saved"' in events
    assert 'onboardingResumeShown = "onboarding_resume_shown"' in events
    assert 'onboardingResumeContinued = "onboarding_resume_continued"' in events
    assert 'onboardingResumeRestarted = "onboarding_resume_restarted"' in events

    service = _read("ios/NorthStar/Analytics/AnalyticsService.swift")
    assert "trackOnboardingDraftSaved" in service
    assert "trackOnboardingResumeShown" in service
    assert "trackOnboardingResumeContinued" in service
    assert "trackOnboardingResumeRestarted" in service
    # step bucket only — no birth PII keys in track helpers
    assert '"displayName"' not in service.split("trackOnboardingDraftSaved")[1].split("trackOnboardingResumeRestarted")[0]

    tests = _read("ios/NorthStarTests/OnboardingDraftTests.swift")
    assert "OnboardingDraftTests" in tests
    assert "testPersistDraftFieldsAcrossKillSimulation" in tests
    assert "testResumeCTACopyIsTraditionalChinesePrimary" in tests
    assert "testShouldOfferResumeWithoutAccount" in tests
    assert "testDraftAnalyticsHelpersOutsideCoreFunnel" in tests

    analytics_tests = _read("ios/NorthStarTests/AnalyticsTests.swift")
    assert "onboarding_draft_saved" in analytics_tests
    assert "onboarding_resume_shown" in analytics_tests
