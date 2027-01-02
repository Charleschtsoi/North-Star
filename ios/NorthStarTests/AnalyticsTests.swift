import XCTest
@testable import NorthStar

/// NS-50 — Analytics core funnel + Mixpanel wiring + growth dashboard.
@MainActor
final class AnalyticsTests: XCTestCase {

    private var memory: MemoryAnalyticsClient!

    override func setUp() async throws {
        memory = MemoryAnalyticsClient()
        AnalyticsService.install(memory)
    }

    override func tearDown() async throws {
        AnalyticsService.install(NoOpAnalyticsClient())
        memory = nil
    }

    // MARK: - AC: core events

    func testCoreFunnelEventNamesMatchAcceptance() {
        let names = AnalyticsEvent.coreFunnel.map(\.rawValue)
        XCTAssertEqual(
            names,
            [
                "signup",
                "birth_submit",
                "chart_view_bazi",
                "chart_view_ziwei",
                "daily_open",
                "push_opt_in",
                "friend_add",
                "paywall_view",
            ]
        )
        // Core funnel is a stable subset; retention companions (NS-60+) may extend allCases.
        let all = Set(AnalyticsEvent.allCases.map(\.rawValue))
        XCTAssertTrue(Set(names).isSubset(of: all))
        XCTAssertTrue(all.contains("morning_ritual_tap"))
        XCTAssertTrue(all.contains("widget_tap"))
        XCTAssertTrue(all.contains("daily_lesson_open"))
        XCTAssertTrue(all.contains("daily_lesson_complete"))
        XCTAssertTrue(all.contains("welcome_back_shown"))
        XCTAssertTrue(all.contains("welcome_back_continue"))
        XCTAssertTrue(all.contains("evening_wind_down_shown"))
        XCTAssertTrue(all.contains("evening_journal_saved"))
        XCTAssertTrue(all.contains("hepan_prompt_view"))
        XCTAssertTrue(all.contains("hepan_prompt_share"))
        XCTAssertTrue(all.contains("hepan_lens_view"))
        XCTAssertTrue(all.contains("hepan_lens_switch"))
        XCTAssertTrue(all.contains("hepan_score_view"))
        XCTAssertTrue(all.contains("hepan_score_detail_expand"))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.hepanScoreView))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.hepanScoreDetailExpand))
        XCTAssertTrue(all.contains("explore_resume_shown"))
        XCTAssertTrue(all.contains("explore_resume_tap"))
        XCTAssertTrue(all.contains("explore_restart_tap"))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.exploreResumeShown))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.exploreResumeTap))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.exploreRestartTap))
        XCTAssertTrue(all.contains("explore_locate_shown"))
        XCTAssertTrue(all.contains("explore_locate_success"))
        XCTAssertTrue(all.contains("explore_locate_skip"))
        XCTAssertTrue(all.contains("explore_locate_dual_peek"))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.exploreLocateShown))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.exploreLocateSuccess))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.exploreLocateSkip))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.exploreLocateDualPeek))
        // NS-108 — unknown-time honesty analytics stay outside coreFunnel.
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.onboardingTimePrecisionUnknown))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.onboardingUnknownToDaily))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.onboardingDingpanInviteTap))
        XCTAssertEqual(
            AnalyticsEvent.onboardingTimePrecisionUnknown.rawValue,
            "onboarding_time_precision_unknown"
        )
        XCTAssertEqual(
            AnalyticsEvent.onboardingUnknownToDaily.rawValue,
            "onboarding_unknown_to_daily"
        )
        XCTAssertEqual(
            AnalyticsEvent.onboardingDingpanInviteTap.rawValue,
            "onboarding_dingpan_invite_tap"
        )
        // NS-109 — auth soft-ask analytics stay outside coreFunnel.
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.authSoftAskShown))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.authSoftAskAccepted))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.authSoftAskDeferred))
        XCTAssertEqual(AnalyticsEvent.authSoftAskShown.rawValue, "auth_soft_ask_shown")
        XCTAssertEqual(AnalyticsEvent.authSoftAskAccepted.rawValue, "auth_soft_ask_accepted")
        XCTAssertEqual(AnalyticsEvent.authSoftAskDeferred.rawValue, "auth_soft_ask_deferred")
        XCTAssertTrue(all.contains("auth_soft_ask_shown"))
        XCTAssertTrue(all.contains("auth_soft_ask_accepted"))
        XCTAssertTrue(all.contains("auth_soft_ask_deferred"))
        // NS-110 — widget day-bound freshness analytics stay outside coreFunnel.
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.widgetFreshnessOk))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.widgetStaleWaiting))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.widgetDeeplinkMiss))
        XCTAssertEqual(AnalyticsEvent.widgetFreshnessOk.rawValue, "widget_freshness_ok")
        // NS-125 — glance-mode set / face rendered outside coreFunnel.
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.widgetGlanceModeSet))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.widgetFaceRendered))
        XCTAssertEqual(AnalyticsEvent.widgetGlanceModeSet.rawValue, "widget_glance_mode_set")
        XCTAssertEqual(AnalyticsEvent.widgetFaceRendered.rawValue, "widget_face_rendered")
        // NS-138 — widget mark-received App Intent outside coreFunnel.
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.widgetMarkReceived))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.widgetMarkReceivedAlreadyDone))
        XCTAssertEqual(AnalyticsEvent.widgetMarkReceived.rawValue, "widget_mark_received")
        XCTAssertEqual(
            AnalyticsEvent.widgetMarkReceivedAlreadyDone.rawValue,
            "widget_mark_received_already_done"
        )
        XCTAssertTrue(all.contains("widget_mark_received"))
        XCTAssertTrue(all.contains("widget_mark_received_already_done"))
        // NS-126 — morning cue stack outside coreFunnel (no raw free-text PII).
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.morningCueSet))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.morningCueCleared))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.morningCueHomeTap))
        XCTAssertEqual(AnalyticsEvent.morningCueSet.rawValue, "morning_cue_set")
        XCTAssertEqual(AnalyticsEvent.morningCueCleared.rawValue, "morning_cue_cleared")
        XCTAssertEqual(AnalyticsEvent.morningCueHomeTap.rawValue, "morning_cue_home_tap")
        XCTAssertTrue(all.contains("morning_cue_set"))
        XCTAssertTrue(all.contains("morning_cue_cleared"))
        XCTAssertTrue(all.contains("morning_cue_home_tap"))
        // NS-127 — consecutive-day soft bridge outside coreFunnel (no streak length).
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.morningConsecutiveBridgeShown))
        XCTAssertEqual(
            AnalyticsEvent.morningConsecutiveBridgeShown.rawValue,
            "morning_consecutive_bridge_shown"
        )
        XCTAssertTrue(all.contains("morning_consecutive_bridge_shown"))
        // NS-128 — IANA TZ travel / quiet-hours defer outside coreFunnel.
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.pushTZUpdated))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.pushDeferredQuietHours))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.pushRitualDayKey))
        XCTAssertEqual(AnalyticsEvent.pushTZUpdated.rawValue, "push_tz_updated")
        XCTAssertEqual(AnalyticsEvent.pushDeferredQuietHours.rawValue, "push_deferred_quiet_hours")
        XCTAssertEqual(AnalyticsEvent.pushRitualDayKey.rawValue, "push_ritual_day_key")
        XCTAssertTrue(all.contains("push_tz_updated"))
        XCTAssertTrue(all.contains("push_deferred_quiet_hours"))
        XCTAssertTrue(all.contains("push_ritual_day_key"))
        // NS-129 — provisional quiet trial / upgrade soft-ask outside coreFunnel.
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.pushAuthStatus))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.pushProvisionalGranted))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.pushUpgradeSoftAskShown))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.pushUpgradeSoftAskAccepted))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.pushUpgradeSoftAskDeclined))
        XCTAssertEqual(AnalyticsEvent.pushAuthStatus.rawValue, "push_auth_status")
        XCTAssertEqual(AnalyticsEvent.pushProvisionalGranted.rawValue, "push_provisional_granted")
        XCTAssertEqual(
            AnalyticsEvent.pushUpgradeSoftAskShown.rawValue,
            "push_upgrade_soft_ask_shown"
        )
        XCTAssertEqual(
            AnalyticsEvent.pushUpgradeSoftAskAccepted.rawValue,
            "push_upgrade_soft_ask_accepted"
        )
        XCTAssertEqual(
            AnalyticsEvent.pushUpgradeSoftAskDeclined.rawValue,
            "push_upgrade_soft_ask_declined"
        )
        XCTAssertTrue(all.contains("push_auth_status"))
        XCTAssertTrue(all.contains("push_provisional_granted"))
        XCTAssertTrue(all.contains("push_upgrade_soft_ask_shown"))
        XCTAssertTrue(all.contains("push_upgrade_soft_ask_accepted"))
        XCTAssertTrue(all.contains("push_upgrade_soft_ask_declined"))
        // NS-156 — post-Allow 「就這樣提醒你」 outside coreFunnel.
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.pushPostAllowConfirmShown))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.pushPostAllowConfirmDismissed))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.pushPostAllowConfirmOpenPrefs))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.pushPostAllowConfirmDisableGuidance))
        XCTAssertEqual(
            AnalyticsEvent.pushPostAllowConfirmShown.rawValue,
            "push_post_allow_confirm_shown"
        )
        XCTAssertEqual(
            AnalyticsEvent.pushPostAllowConfirmDismissed.rawValue,
            "push_post_allow_confirm_dismissed"
        )
        XCTAssertEqual(
            AnalyticsEvent.pushPostAllowConfirmOpenPrefs.rawValue,
            "push_post_allow_confirm_open_prefs"
        )
        XCTAssertEqual(
            AnalyticsEvent.pushPostAllowConfirmDisableGuidance.rawValue,
            "push_post_allow_confirm_disable_guidance"
        )
        XCTAssertTrue(all.contains("push_post_allow_confirm_shown"))
        XCTAssertTrue(all.contains("push_post_allow_confirm_dismissed"))
        XCTAssertTrue(all.contains("push_post_allow_confirm_open_prefs"))
        XCTAssertTrue(all.contains("push_post_allow_confirm_disable_guidance"))
        // NS-157 — 「語氣守門」 tone lint outside coreFunnel.
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.pushToneLintFail))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.pushToneLintRewrite))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.pushToneLintFallback))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.pushToneLintFallbackAlert))
        XCTAssertEqual(AnalyticsEvent.pushToneLintFail.rawValue, "push_tone_lint_fail")
        XCTAssertEqual(AnalyticsEvent.pushToneLintRewrite.rawValue, "push_tone_lint_rewrite")
        XCTAssertEqual(AnalyticsEvent.pushToneLintFallback.rawValue, "push_tone_lint_fallback")
        XCTAssertEqual(
            AnalyticsEvent.pushToneLintFallbackAlert.rawValue,
            "push_tone_lint_fallback_alert"
        )
        XCTAssertTrue(all.contains("push_tone_lint_fail"))
        XCTAssertTrue(all.contains("push_tone_lint_rewrite"))
        XCTAssertTrue(all.contains("push_tone_lint_fallback"))
        XCTAssertTrue(all.contains("push_tone_lint_fallback_alert"))
        XCTAssertEqual(AnalyticsEvent.pushToneLintFail.titleZh, "語氣守門未過")
        XCTAssertEqual(AnalyticsEvent.pushToneLintRewrite.titleZh, "語氣守門改寫")
        XCTAssertEqual(AnalyticsEvent.pushToneLintFallback.titleZh, "語氣守門後備句")
        XCTAssertEqual(AnalyticsEvent.pushToneLintFallbackAlert.titleZh, "語氣守門後備偏高")
        // NS-130 — 「今天我關心」 focus lens outside coreFunnel.
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.dailyFocusLensShown))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.dailyFocusLensChanged))
        XCTAssertEqual(AnalyticsEvent.dailyFocusLensShown.rawValue, "daily_focus_lens_shown")
        XCTAssertEqual(AnalyticsEvent.dailyFocusLensChanged.rawValue, "daily_focus_lens_changed")
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.dailyStoriesShareRender))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.dailyStoriesShareMeterOptIn))
        XCTAssertEqual(
            AnalyticsEvent.dailyStoriesShareRender.rawValue,
            "daily_stories_share_render"
        )
        XCTAssertEqual(
            AnalyticsEvent.dailyStoriesShareMeterOptIn.rawValue,
            "daily_stories_share_meter_opt_in"
        )
        XCTAssertTrue(all.contains("daily_focus_lens_shown"))
        XCTAssertTrue(all.contains("daily_focus_lens_changed"))
        XCTAssertEqual(DailyFocusLens.domainPropertyKey, "daily_focus_lens_domain")
        XCTAssertEqual(AnalyticsEvent.widgetStaleWaiting.rawValue, "widget_stale_waiting")
        XCTAssertEqual(AnalyticsEvent.widgetDeeplinkMiss.rawValue, "widget_deeplink_miss")
        XCTAssertTrue(all.contains("widget_freshness_ok"))
        XCTAssertTrue(all.contains("widget_stale_waiting"))
        XCTAssertTrue(all.contains("widget_deeplink_miss"))
        // NS-111 — evening complete / snooze / skip / reopen glance outside coreFunnel.
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.eveningComplete))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.eveningSnooze))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.eveningSkip))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.eveningReopenGlance))
        XCTAssertEqual(AnalyticsEvent.eveningComplete.rawValue, "evening_complete")
        XCTAssertEqual(AnalyticsEvent.eveningSnooze.rawValue, "evening_snooze")
        XCTAssertEqual(AnalyticsEvent.eveningSkip.rawValue, "evening_skip")
        XCTAssertEqual(AnalyticsEvent.eveningReopenGlance.rawValue, "evening_reopen_glance")
        XCTAssertTrue(all.contains("evening_complete"))
        XCTAssertTrue(all.contains("evening_snooze"))
        XCTAssertTrue(all.contains("evening_skip"))
        XCTAssertTrue(all.contains("evening_reopen_glance"))
        // NS-112 — morning micro-intent outside coreFunnel.
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.morningMicroIntentShown))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.morningMicroIntentChosen))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.morningMicroIntentSkipped))
        XCTAssertEqual(AnalyticsEvent.morningMicroIntentShown.rawValue, "morning_micro_intent_shown")
        XCTAssertEqual(AnalyticsEvent.morningMicroIntentChosen.rawValue, "morning_micro_intent_chosen")
        XCTAssertEqual(AnalyticsEvent.morningMicroIntentSkipped.rawValue, "morning_micro_intent_skipped")
        XCTAssertTrue(all.contains("morning_micro_intent_shown"))
        XCTAssertTrue(all.contains("morning_micro_intent_chosen"))
        XCTAssertTrue(all.contains("morning_micro_intent_skipped"))
        // NS-113 — in-app Daily day rollover outside coreFunnel.
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.dailyDayRollover))
        XCTAssertEqual(AnalyticsEvent.dailyDayRollover.rawValue, "daily_day_rollover")
        XCTAssertTrue(all.contains("daily_day_rollover"))
        // NS-114 — morning ignore auto-cooldown outside coreFunnel.
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.pushIgnoreStreak))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.pushCooldownEntered))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.pushCooldownExited))
        XCTAssertEqual(AnalyticsEvent.pushIgnoreStreak.rawValue, "push_ignore_streak")
        XCTAssertEqual(AnalyticsEvent.pushCooldownEntered.rawValue, "push_cooldown_entered")
        XCTAssertEqual(AnalyticsEvent.pushCooldownExited.rawValue, "push_cooldown_exited")
        XCTAssertTrue(all.contains("push_ignore_streak"))
        XCTAssertTrue(all.contains("push_cooldown_entered"))
        XCTAssertTrue(all.contains("push_cooldown_exited"))
        // NS-115 — category toggles outside coreFunnel; correlate with push_opt_out.
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.pushCategoryToggled))
        XCTAssertEqual(AnalyticsEvent.pushCategoryToggled.rawValue, "push_category_toggled")
        XCTAssertTrue(all.contains("push_category_toggled"))
        XCTAssertTrue(all.contains("push_opt_out"))
        // NS-116 — ritual paywall gate / soft upsell outside coreFunnel.
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.dailyPaywallBlockedMidRitual))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.dailySoftUpsellAfterComplete))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.dailySoftUpsellDismiss))
        XCTAssertEqual(
            AnalyticsEvent.dailyPaywallBlockedMidRitual.rawValue,
            "daily_paywall_blocked_mid_ritual"
        )
        XCTAssertEqual(
            AnalyticsEvent.dailySoftUpsellAfterComplete.rawValue,
            "daily_soft_upsell_after_complete"
        )
        XCTAssertEqual(
            AnalyticsEvent.dailySoftUpsellDismiss.rawValue,
            "daily_soft_upsell_dismiss"
        )
        XCTAssertTrue(all.contains("daily_paywall_blocked_mid_ritual"))
        XCTAssertTrue(all.contains("daily_soft_upsell_after_complete"))
        XCTAssertTrue(all.contains("daily_soft_upsell_dismiss"))
        // NS-117 — 「兩種天氣」 soft divergence outside coreFunnel.
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.dailyDivergenceShown))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.dailyDivergenceBaziFocus))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.dailyDivergenceZiweiFocus))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.dailyDivergenceChartHandoff))
        XCTAssertEqual(AnalyticsEvent.dailyDivergenceShown.rawValue, "daily_divergence_shown")
        XCTAssertEqual(
            AnalyticsEvent.dailyDivergenceBaziFocus.rawValue,
            "daily_divergence_bazi_focus"
        )
        XCTAssertEqual(
            AnalyticsEvent.dailyDivergenceZiweiFocus.rawValue,
            "daily_divergence_ziwei_focus"
        )
        XCTAssertEqual(
            AnalyticsEvent.dailyDivergenceChartHandoff.rawValue,
            "daily_divergence_chart_handoff"
        )
        XCTAssertTrue(all.contains("daily_divergence_shown"))
        XCTAssertTrue(all.contains("daily_divergence_bazi_focus"))
        XCTAssertTrue(all.contains("daily_divergence_ziwei_focus"))
        XCTAssertTrue(all.contains("daily_divergence_chart_handoff"))
        // NS-118 — 「今日相處」 day-bound glance outside coreFunnel.
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.hepanTodayView))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.hepanTodayComplete))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.hepanTodayListHighlightDismiss))
        XCTAssertEqual(AnalyticsEvent.hepanTodayView.rawValue, "hepan_today_view")
        XCTAssertEqual(AnalyticsEvent.hepanTodayComplete.rawValue, "hepan_today_complete")
        XCTAssertEqual(
            AnalyticsEvent.hepanTodayListHighlightDismiss.rawValue,
            "hepan_today_list_highlight_dismiss"
        )
        XCTAssertTrue(all.contains("hepan_today_view"))
        XCTAssertTrue(all.contains("hepan_today_complete"))
        XCTAssertTrue(all.contains("hepan_today_list_highlight_dismiss"))
        // NS-133 — 合盤 「何以如此」 dual provenance outside coreFunnel.
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.hepanWhyOpen))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.hepanWhyComplete))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.hepanWhyDualShown))
        XCTAssertEqual(AnalyticsEvent.hepanWhyOpen.rawValue, "hepan_why_open")
        XCTAssertEqual(AnalyticsEvent.hepanWhyComplete.rawValue, "hepan_why_complete")
        XCTAssertEqual(AnalyticsEvent.hepanWhyDualShown.rawValue, "hepan_why_dual_shown")
        XCTAssertTrue(all.contains("hepan_why_open"))
        XCTAssertTrue(all.contains("hepan_why_complete"))
        XCTAssertTrue(all.contains("hepan_why_dual_shown"))
        // NS-135 — 「溫故」 outside coreFunnel; distinct from NS-64 / NS-121.
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.wenguShown))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.wenguOpen))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.wenguReturnDaily))
        XCTAssertEqual(AnalyticsEvent.wenguShown.rawValue, "wengu_shown")
        XCTAssertEqual(AnalyticsEvent.wenguOpen.rawValue, "wengu_open")
        XCTAssertEqual(AnalyticsEvent.wenguReturnDaily.rawValue, "wengu_return_daily")
        XCTAssertTrue(all.contains("wengu_shown"))
        XCTAssertTrue(all.contains("wengu_open"))
        XCTAssertTrue(all.contains("wengu_return_daily"))
        XCTAssertNotEqual(AnalyticsEvent.wenguShown.rawValue, "daily_lesson_open")
        XCTAssertNotEqual(AnalyticsEvent.wenguShown.rawValue, "explore_curiosity_shown")
        // NS-140 — 「昨夜所念」 outside coreFunnel; length bucket only.
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.morningSeedSet))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.morningSeedShown))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.morningSeedDismissed))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.morningSeedCleared))
        XCTAssertEqual(AnalyticsEvent.morningSeedSet.rawValue, "morning_seed_set")
        XCTAssertEqual(AnalyticsEvent.morningSeedShown.rawValue, "morning_seed_shown")
        XCTAssertEqual(AnalyticsEvent.morningSeedDismissed.rawValue, "morning_seed_dismissed")
        XCTAssertEqual(AnalyticsEvent.morningSeedCleared.rawValue, "morning_seed_cleared")
        XCTAssertTrue(all.contains("morning_seed_set"))
        XCTAssertTrue(all.contains("morning_seed_shown"))
        XCTAssertTrue(all.contains("morning_seed_dismissed"))
        XCTAssertTrue(all.contains("morning_seed_cleared"))
        // NS-141 — 「醒神漸顯」 staging outside coreFunnel.
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.morningStagedOpen))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.morningStageBExpand))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.morningStageBScroll))
        XCTAssertEqual(AnalyticsEvent.morningStagedOpen.rawValue, "morning_staged_open")
        XCTAssertEqual(AnalyticsEvent.morningStageBExpand.rawValue, "morning_stage_b_expand")
        XCTAssertEqual(AnalyticsEvent.morningStageBScroll.rawValue, "morning_stage_b_scroll")
        XCTAssertTrue(all.contains("morning_staged_open"))
        XCTAssertTrue(all.contains("morning_stage_b_expand"))
        XCTAssertTrue(all.contains("morning_stage_b_scroll"))
        // NS-143 — 「稍後再看」 snooze outside coreFunnel.
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.pushSnoozeTapped))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.pushSnoozeDelivered))
        XCTAssertEqual(AnalyticsEvent.pushSnoozeTapped.rawValue, "push_snooze_tapped")
        XCTAssertEqual(AnalyticsEvent.pushSnoozeDelivered.rawValue, "push_snooze_delivered")
        XCTAssertTrue(all.contains("push_snooze_tapped"))
        XCTAssertTrue(all.contains("push_snooze_delivered"))
        XCTAssertEqual(AnalyticsEvent.pushSnoozeTapped.titleZh, "稍後再看")
        // NS-144 — 「難日天氣」 hard-day composition outside coreFunnel.
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.dailyHardDayShown))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.dailyHardDayOptionalMoveTapped))
        XCTAssertEqual(AnalyticsEvent.dailyHardDayShown.rawValue, "daily_hard_day_shown")
        XCTAssertEqual(
            AnalyticsEvent.dailyHardDayOptionalMoveTapped.rawValue,
            "daily_hard_day_optional_move_tapped"
        )
        XCTAssertTrue(all.contains("daily_hard_day_shown"))
        XCTAssertTrue(all.contains("daily_hard_day_optional_move_tapped"))
        XCTAssertEqual(AnalyticsEvent.dailyHardDayShown.titleZh, "顯示難日天氣")
        XCTAssertEqual(AnalyticsEvent.dailyHardDayOptionalMoveTapped.titleZh, "點擊難日可選")
        // NS-145 — 「這句留下」 private bookmark outside coreFunnel.
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.dailyLineBookmarkSet))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.dailyLineBookmarkCleared))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.dailyLineBookmarkReshown))
        XCTAssertEqual(AnalyticsEvent.dailyLineBookmarkSet.rawValue, "daily_line_bookmark_set")
        XCTAssertEqual(AnalyticsEvent.dailyLineBookmarkCleared.rawValue, "daily_line_bookmark_cleared")
        XCTAssertEqual(AnalyticsEvent.dailyLineBookmarkReshown.rawValue, "daily_line_bookmark_reshown")
        XCTAssertTrue(all.contains("daily_line_bookmark_set"))
        XCTAssertTrue(all.contains("daily_line_bookmark_cleared"))
        XCTAssertTrue(all.contains("daily_line_bookmark_reshown"))
        XCTAssertEqual(AnalyticsEvent.dailyLineBookmarkSet.titleZh, "留下今日一句")
        XCTAssertEqual(AnalyticsEvent.dailyLineBookmarkCleared.titleZh, "清除留下的一句")
        XCTAssertEqual(AnalyticsEvent.dailyLineBookmarkReshown.titleZh, "再看留下的一句")
        // NS-158 — soft 「今日落實」 outside coreFunnel (no completion streak).
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.dailyCarrySet))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.dailyCarryCleared))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.dailyCarryGlanceShown))
        XCTAssertEqual(AnalyticsEvent.dailyCarrySet.rawValue, "daily_carry_set")
        XCTAssertEqual(AnalyticsEvent.dailyCarryCleared.rawValue, "daily_carry_cleared")
        XCTAssertEqual(AnalyticsEvent.dailyCarryGlanceShown.rawValue, "daily_carry_glance_shown")
        XCTAssertTrue(all.contains("daily_carry_set"))
        XCTAssertTrue(all.contains("daily_carry_cleared"))
        XCTAssertTrue(all.contains("daily_carry_glance_shown"))
        XCTAssertEqual(AnalyticsEvent.dailyCarrySet.titleZh, "設定今日落實")
        XCTAssertEqual(AnalyticsEvent.dailyCarryCleared.titleZh, "清除今日落實")
        XCTAssertEqual(AnalyticsEvent.dailyCarryGlanceShown.titleZh, "顯示今日落實一瞥")
        // NS-146 — 解除合盤 soft revoke outside coreFunnel.
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.hepanRevokeOpened))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.hepanRevokeConfirmed))
        XCTAssertEqual(AnalyticsEvent.hepanRevokeOpened.rawValue, "hepan_revoke_opened")
        XCTAssertEqual(AnalyticsEvent.hepanRevokeConfirmed.rawValue, "hepan_revoke_confirmed")
        XCTAssertTrue(all.contains("hepan_revoke_opened"))
        XCTAssertTrue(all.contains("hepan_revoke_confirmed"))
        XCTAssertEqual(AnalyticsEvent.hepanRevokeOpened.titleZh, "開啟解除合盤")
        XCTAssertEqual(AnalyticsEvent.hepanRevokeConfirmed.titleZh, "確認解除合盤")
        // NS-147 — 「難處天氣」 friction composition outside coreFunnel.
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.hepanFrictionShown))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.hepanFrictionOptionalMoveTapped))
        XCTAssertEqual(AnalyticsEvent.hepanFrictionShown.rawValue, "hepan_friction_shown")
        XCTAssertEqual(
            AnalyticsEvent.hepanFrictionOptionalMoveTapped.rawValue,
            "hepan_friction_optional_move_tapped"
        )
        XCTAssertTrue(all.contains("hepan_friction_shown"))
        XCTAssertTrue(all.contains("hepan_friction_optional_move_tapped"))
        XCTAssertEqual(AnalyticsEvent.hepanFrictionShown.titleZh, "顯示難處天氣")
        XCTAssertEqual(AnalyticsEvent.hepanFrictionOptionalMoveTapped.titleZh, "點擊難處可選")
        // NS-148 — 「同一件事 · 兩種說法」 bridge outside coreFunnel.
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.exploreBridgeOpen))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.exploreBridgeComplete))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.exploreBridgeChartToggle))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.exploreBridgeNudgeShown))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.exploreBridgeDailyReturn))
        XCTAssertEqual(AnalyticsEvent.exploreBridgeOpen.rawValue, "explore_bridge_open")
        XCTAssertEqual(AnalyticsEvent.exploreBridgeComplete.rawValue, "explore_bridge_complete")
        XCTAssertEqual(AnalyticsEvent.exploreBridgeChartToggle.rawValue, "explore_bridge_chart_toggle")
        XCTAssertEqual(AnalyticsEvent.exploreBridgeNudgeShown.rawValue, "explore_bridge_nudge_shown")
        XCTAssertEqual(AnalyticsEvent.exploreBridgeDailyReturn.rawValue, "explore_bridge_daily_return")
        XCTAssertTrue(all.contains("explore_bridge_open"))
        XCTAssertTrue(all.contains("explore_bridge_complete"))
        XCTAssertTrue(all.contains("explore_bridge_chart_toggle"))
        XCTAssertTrue(all.contains("explore_bridge_nudge_shown"))
        XCTAssertTrue(all.contains("explore_bridge_daily_return"))
        XCTAssertEqual(AnalyticsEvent.exploreBridgeOpen.titleZh, "開啟同一件事橋接")
        XCTAssertEqual(AnalyticsEvent.exploreBridgeComplete.titleZh, "完成雙說法面板")
        XCTAssertEqual(AnalyticsEvent.exploreBridgeChartToggle.titleZh, "從橋接切換命盤")
        XCTAssertEqual(AnalyticsEvent.exploreBridgeNudgeShown.titleZh, "顯示橋接下一個好奇")
        XCTAssertEqual(AnalyticsEvent.exploreBridgeDailyReturn.titleZh, "從橋接回每日")
        // NS-149 — 「這一頁夠了」 finite close outside coreFunnel.
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.explorePageClose))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.explorePageNudgeAccept))
        XCTAssertEqual(AnalyticsEvent.explorePageClose.rawValue, "explore_page_close")
        XCTAssertEqual(AnalyticsEvent.explorePageNudgeAccept.rawValue, "explore_page_nudge_accept")
        XCTAssertTrue(all.contains("explore_page_close"))
        XCTAssertTrue(all.contains("explore_page_nudge_accept"))
        XCTAssertEqual(AnalyticsEvent.explorePageClose.titleZh, "這一頁夠了")
        XCTAssertEqual(AnalyticsEvent.explorePageNudgeAccept.titleZh, "接下一個好奇")
        // NS-150 — 「排盤中」 anticipation wait outside coreFunnel.
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.onboardingChartBuildingShown))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.onboardingChartBuildingReadyMs))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.onboardingChartBuildingFailed))
        XCTAssertEqual(
            AnalyticsEvent.onboardingChartBuildingShown.rawValue,
            "onboarding_chart_building_shown"
        )
        XCTAssertEqual(
            AnalyticsEvent.onboardingChartBuildingReadyMs.rawValue,
            "onboarding_chart_building_ready_ms"
        )
        XCTAssertEqual(
            AnalyticsEvent.onboardingChartBuildingFailed.rawValue,
            "onboarding_chart_building_failed"
        )
        XCTAssertTrue(all.contains("onboarding_chart_building_shown"))
        XCTAssertTrue(all.contains("onboarding_chart_building_ready_ms"))
        XCTAssertTrue(all.contains("onboarding_chart_building_failed"))
        XCTAssertEqual(AnalyticsEvent.onboardingChartBuildingShown.titleZh, "顯示排盤中")
        XCTAssertEqual(AnalyticsEvent.onboardingChartBuildingReadyMs.titleZh, "排盤完成耗時")
        XCTAssertEqual(AnalyticsEvent.onboardingChartBuildingFailed.titleZh, "排盤失敗")
        // NS-136 — 「兩種視角」 dual-lens beat outside coreFunnel.
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.onboardingDualLensShown))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.onboardingDualLensPeekBazi))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.onboardingDualLensPeekZwds))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.onboardingDualLensContinued))
        XCTAssertEqual(
            AnalyticsEvent.onboardingDualLensShown.rawValue,
            "onboarding_dual_lens_shown"
        )
        XCTAssertEqual(
            AnalyticsEvent.onboardingDualLensPeekBazi.rawValue,
            "onboarding_dual_lens_peek_bazi"
        )
        XCTAssertEqual(
            AnalyticsEvent.onboardingDualLensPeekZwds.rawValue,
            "onboarding_dual_lens_peek_zwds"
        )
        XCTAssertEqual(
            AnalyticsEvent.onboardingDualLensContinued.rawValue,
            "onboarding_dual_lens_continued"
        )
        XCTAssertTrue(all.contains("onboarding_dual_lens_shown"))
        XCTAssertTrue(all.contains("onboarding_dual_lens_peek_bazi"))
        XCTAssertTrue(all.contains("onboarding_dual_lens_peek_zwds"))
        XCTAssertTrue(all.contains("onboarding_dual_lens_continued"))
        // NS-119 — mutual visibility scope outside coreFunnel.
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.hepanVisibilityDefaultView))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.hepanVisibilityOptInPending))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.hepanVisibilityMutualEnabled))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.hepanVisibilityRevoked))
        XCTAssertEqual(
            AnalyticsEvent.hepanVisibilityDefaultView.rawValue,
            "hepan_visibility_default_view"
        )
        XCTAssertEqual(
            AnalyticsEvent.hepanVisibilityOptInPending.rawValue,
            "hepan_visibility_opt_in_pending"
        )
        XCTAssertEqual(
            AnalyticsEvent.hepanVisibilityMutualEnabled.rawValue,
            "hepan_visibility_mutual_enabled"
        )
        XCTAssertEqual(
            AnalyticsEvent.hepanVisibilityRevoked.rawValue,
            "hepan_visibility_revoked"
        )
        XCTAssertTrue(all.contains("hepan_visibility_default_view"))
        XCTAssertTrue(all.contains("hepan_visibility_opt_in_pending"))
        XCTAssertTrue(all.contains("hepan_visibility_mutual_enabled"))
        XCTAssertTrue(all.contains("hepan_visibility_revoked"))
        XCTAssertTrue(all.contains("cold_open_landed_daily"))
        XCTAssertTrue(all.contains("onboarding_wow_shown"))
        XCTAssertTrue(all.contains("onboarding_to_daily_tap"))
        XCTAssertTrue(all.contains("onboarding_wow_skipped_secondary"))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.onboardingWowShown))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.onboardingToDailyTap))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.onboardingWowSkippedSecondary))
        // NS-121 — 「下一個好奇」 outside coreFunnel.
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.exploreCuriosityShown))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.exploreCuriosityBookmark))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.exploreCuriosityDismiss))
        XCTAssertEqual(AnalyticsEvent.exploreCuriosityShown.rawValue, "explore_curiosity_shown")
        XCTAssertEqual(
            AnalyticsEvent.exploreCuriosityBookmark.rawValue,
            "explore_curiosity_bookmark"
        )
        XCTAssertEqual(
            AnalyticsEvent.exploreCuriosityDismiss.rawValue,
            "explore_curiosity_dismiss"
        )
        XCTAssertTrue(all.contains("explore_curiosity_shown"))
        XCTAssertTrue(all.contains("explore_curiosity_bookmark"))
        XCTAssertTrue(all.contains("explore_curiosity_dismiss"))
        // NS-122 — mid-onboarding draft resume outside coreFunnel.
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.onboardingDraftSaved))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.onboardingResumeShown))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.onboardingResumeContinued))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.onboardingResumeRestarted))
        XCTAssertEqual(AnalyticsEvent.onboardingDraftSaved.rawValue, "onboarding_draft_saved")
        XCTAssertEqual(AnalyticsEvent.onboardingResumeShown.rawValue, "onboarding_resume_shown")
        XCTAssertEqual(
            AnalyticsEvent.onboardingResumeContinued.rawValue,
            "onboarding_resume_continued"
        )
        XCTAssertEqual(
            AnalyticsEvent.onboardingResumeRestarted.rawValue,
            "onboarding_resume_restarted"
        )
        XCTAssertTrue(all.contains("onboarding_draft_saved"))
        XCTAssertTrue(all.contains("onboarding_resume_shown"))
        XCTAssertTrue(all.contains("onboarding_resume_continued"))
        XCTAssertTrue(all.contains("onboarding_resume_restarted"))
        // NS-123 — 「排盤用性別」 why-first outside coreFunnel.
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.onboardingGenderShown))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.onboardingGenderSelected))
        XCTAssertEqual(AnalyticsEvent.onboardingGenderShown.rawValue, "onboarding_gender_shown")
        XCTAssertEqual(
            AnalyticsEvent.onboardingGenderSelected.rawValue,
            "onboarding_gender_selected"
        )
        XCTAssertTrue(all.contains("onboarding_gender_shown"))
        XCTAssertTrue(all.contains("onboarding_gender_selected"))
        // NS-137 — birth-place why-first outside coreFunnel.
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.onboardingCityShown))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.onboardingCitySelected))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.onboardingCitySkipped))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.onboardingCityGPSTapped))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.onboardingCityGPSDenied))
        XCTAssertEqual(AnalyticsEvent.onboardingCityShown.rawValue, "onboarding_city_shown")
        XCTAssertEqual(AnalyticsEvent.onboardingCitySelected.rawValue, "onboarding_city_selected")
        XCTAssertEqual(AnalyticsEvent.onboardingCitySkipped.rawValue, "onboarding_city_skipped")
        XCTAssertEqual(AnalyticsEvent.onboardingCityGPSTapped.rawValue, "onboarding_city_gps_tapped")
        XCTAssertEqual(AnalyticsEvent.onboardingCityGPSDenied.rawValue, "onboarding_city_gps_denied")
        XCTAssertTrue(all.contains("onboarding_city_shown"))
        XCTAssertTrue(all.contains("onboarding_city_selected"))
        XCTAssertTrue(all.contains("onboarding_city_skipped"))
        XCTAssertTrue(all.contains("onboarding_city_gps_tapped"))
        XCTAssertTrue(all.contains("onboarding_city_gps_denied"))
    }

    func testOnboardingGenderAnalyticsHelpers() {
        AnalyticsService.shared.trackOnboardingGenderShown(step: 3)
        AnalyticsService.shared.trackOnboardingGenderSelected(step: 3, value: "female")
        XCTAssertEqual(memory.count(of: .onboardingGenderShown), 1)
        XCTAssertEqual(memory.count(of: .onboardingGenderSelected), 1)
        XCTAssertEqual(memory.events[0].properties["step"], "3")
        XCTAssertEqual(memory.events[0].properties["surface"], "onboarding")
        XCTAssertEqual(memory.events[1].properties["value"], "female")
        XCTAssertEqual(memory.events[1].properties["step"], "3")
        // No birth PII beyond engine enum.
        XCTAssertNil(memory.events[1].properties["display_name"])
    }

    func testOnboardingCityAnalyticsHelpers() {
        AnalyticsService.shared.trackOnboardingCityShown(step: 5)
        AnalyticsService.shared.trackOnboardingCitySelected(
            step: 5,
            cityId: "tp",
            precision: "exact"
        )
        AnalyticsService.shared.trackOnboardingCitySkipped(step: 5)
        AnalyticsService.shared.trackOnboardingCityGPSTapped(step: 5)
        AnalyticsService.shared.trackOnboardingCityGPSDenied(step: 5)
        XCTAssertEqual(memory.count(of: .onboardingCityShown), 1)
        XCTAssertEqual(memory.count(of: .onboardingCitySelected), 1)
        XCTAssertEqual(memory.count(of: .onboardingCitySkipped), 1)
        XCTAssertEqual(memory.count(of: .onboardingCityGPSTapped), 1)
        XCTAssertEqual(memory.count(of: .onboardingCityGPSDenied), 1)
        XCTAssertEqual(memory.events[0].properties["step"], "5")
        XCTAssertEqual(memory.events[1].properties["city_id"], "tp")
        XCTAssertEqual(memory.events[1].properties["precision"], "exact")
        // Never dump raw lat/lon into analytics.
        XCTAssertNil(memory.events[1].properties["latitude"])
        XCTAssertNil(memory.events[1].properties["longitude"])
    }

    func testOnboardingCalendarWhyAnalyticsHelpers() {
        AnalyticsService.shared.trackOnboardingCalendarSystemSelected(step: 2, value: "lunar")
        AnalyticsService.shared.trackOnboardingLeapMonthUsed(step: 2, year: 2020, month: 4)
        AnalyticsService.shared.trackOnboardingLichunNoteExpanded(step: 2)
        XCTAssertEqual(memory.count(of: .onboardingCalendarSystemSelected), 1)
        XCTAssertEqual(memory.count(of: .onboardingLeapMonthUsed), 1)
        XCTAssertEqual(memory.count(of: .onboardingLichunNoteExpanded), 1)
        XCTAssertEqual(AnalyticsEvent.onboardingCalendarSystemSelected.rawValue, "onboarding_calendar_system_selected")
        XCTAssertEqual(AnalyticsEvent.onboardingLeapMonthUsed.rawValue, "onboarding_leap_month_used")
        XCTAssertEqual(AnalyticsEvent.onboardingLichunNoteExpanded.rawValue, "onboarding_lichun_note_expanded")
        XCTAssertEqual(AnalyticsEvent.onboardingCalendarSystemSelected.titleZh, "選擇曆法")
        XCTAssertEqual(AnalyticsEvent.onboardingLeapMonthUsed.titleZh, "選用閏月")
        XCTAssertEqual(AnalyticsEvent.onboardingLichunNoteExpanded.titleZh, "展開立春說明")
        XCTAssertEqual(memory.events[0].properties["value"], "lunar")
        XCTAssertEqual(memory.events[0].properties["step"], "2")
        XCTAssertEqual(memory.events[1].properties["year"], "2020")
        XCTAssertEqual(memory.events[1].properties["month"], "4")
        // No full birth day / name PII on leap event.
        XCTAssertNil(memory.events[1].properties["day"])
        XCTAssertNil(memory.events[1].properties["display_name"])
        let all = AnalyticsEvent.allCases.map(\.rawValue)
        XCTAssertTrue(all.contains("onboarding_calendar_system_selected"))
        XCTAssertTrue(all.contains("onboarding_leap_month_used"))
        XCTAssertTrue(all.contains("onboarding_lichun_note_expanded"))
    }

    func testJieQiReinviteAnalyticsHelpers() {
        AnalyticsService.shared.trackJieQiReinviteEligible(termId: "2026-02-18#4", quietDays: 10)
        AnalyticsService.shared.trackJieQiReinviteShown(termId: "2026-02-18#4", quietDays: 10)
        AnalyticsService.shared.trackJieQiReinvitePushSent(termId: "2026-02-18#4")
        AnalyticsService.shared.trackJieQiReinviteOpened(termId: "2026-02-18#4", source: "push")
        AnalyticsService.shared.trackJieQiReinviteDismissed(termId: "2026-02-18#4")
        XCTAssertEqual(memory.count(of: .jieqiReinviteEligible), 1)
        XCTAssertEqual(memory.count(of: .jieqiReinviteShown), 1)
        XCTAssertEqual(memory.count(of: .jieqiReinvitePushSent), 1)
        XCTAssertEqual(memory.count(of: .jieqiReinviteOpened), 1)
        XCTAssertEqual(memory.count(of: .jieqiReinviteDismissed), 1)
        XCTAssertEqual(AnalyticsEvent.jieqiReinviteEligible.rawValue, "jieqi_reinvite_eligible")
        XCTAssertEqual(AnalyticsEvent.jieqiReinviteShown.rawValue, "jieqi_reinvite_shown")
        XCTAssertEqual(AnalyticsEvent.jieqiReinvitePushSent.rawValue, "jieqi_reinvite_push_sent")
        XCTAssertEqual(AnalyticsEvent.jieqiReinviteOpened.rawValue, "jieqi_reinvite_opened")
        XCTAssertEqual(AnalyticsEvent.jieqiReinviteDismissed.rawValue, "jieqi_reinvite_dismissed")
        XCTAssertEqual(AnalyticsEvent.jieqiReinviteEligible.titleZh, "節氣新氣符合邀請")
        XCTAssertEqual(AnalyticsEvent.jieqiReinviteShown.titleZh, "顯示節氣新氣")
        XCTAssertEqual(AnalyticsEvent.jieqiReinvitePushSent.titleZh, "發送節氣新氣推播")
        XCTAssertEqual(AnalyticsEvent.jieqiReinviteOpened.titleZh, "開啟節氣新氣")
        XCTAssertEqual(AnalyticsEvent.jieqiReinviteDismissed.titleZh, "關閉節氣新氣")
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.jieqiReinviteShown))
        XCTAssertEqual(memory.events[0].properties["term_id"], "2026-02-18#4")
        XCTAssertEqual(memory.events[3].properties["source"], "push")
        let all = AnalyticsEvent.allCases.map(\.rawValue)
        XCTAssertTrue(all.contains("jieqi_reinvite_eligible"))
        XCTAssertTrue(all.contains("jieqi_reinvite_shown"))
        XCTAssertTrue(all.contains("jieqi_reinvite_push_sent"))
        XCTAssertTrue(all.contains("jieqi_reinvite_opened"))
        XCTAssertTrue(all.contains("jieqi_reinvite_dismissed"))
    }

    func testReactivationQuietAnalyticsHelpers() {
        AnalyticsService.shared.trackReactivationIgnoreCount(streak: 1)
        AnalyticsService.shared.trackReactivationQuietEntered(streak: 2)
        AnalyticsService.shared.trackReactivationQuietExited(reason: "daily_open")
        XCTAssertEqual(memory.count(of: .reactivationIgnoreCount), 1)
        XCTAssertEqual(memory.count(of: .reactivationQuietEntered), 1)
        XCTAssertEqual(memory.count(of: .reactivationQuietExited), 1)
        XCTAssertEqual(AnalyticsEvent.reactivationIgnoreCount.rawValue, "reactivation_ignore_count")
        XCTAssertEqual(AnalyticsEvent.reactivationQuietEntered.rawValue, "reactivation_quiet_entered")
        XCTAssertEqual(AnalyticsEvent.reactivationQuietExited.rawValue, "reactivation_quiet_exited")
        XCTAssertEqual(AnalyticsEvent.reactivationIgnoreCount.titleZh, "再啟忽略次數")
        XCTAssertEqual(AnalyticsEvent.reactivationQuietEntered.titleZh, "進入再啟安靜")
        XCTAssertEqual(AnalyticsEvent.reactivationQuietExited.titleZh, "結束再啟安靜")
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.reactivationQuietEntered))
        XCTAssertEqual(memory.events[0].properties["streak"], "1")
        XCTAssertEqual(memory.events[2].properties["reason"], "daily_open")
        let all = AnalyticsEvent.allCases.map(\.rawValue)
        XCTAssertTrue(all.contains("reactivation_ignore_count"))
        XCTAssertTrue(all.contains("reactivation_quiet_entered"))
        XCTAssertTrue(all.contains("reactivation_quiet_exited"))
    }

    func testMorningEarlyCloseAnalyticsHelpers() {
        AnalyticsService.shared.trackMorningEarlyClose(dayKey: "2026-12-29", durationSec: 42)
        AnalyticsService.shared.trackMorningEarlyCloseThenExpand(
            dayKey: "2026-12-29",
            via: "glance_expand"
        )
        XCTAssertEqual(memory.count(of: .morningEarlyClose), 1)
        XCTAssertEqual(memory.count(of: .morningEarlyCloseThenExpand), 1)
        XCTAssertEqual(AnalyticsEvent.morningEarlyClose.rawValue, "morning_early_close")
        XCTAssertEqual(
            AnalyticsEvent.morningEarlyCloseThenExpand.rawValue,
            "morning_early_close_then_expand"
        )
        XCTAssertEqual(AnalyticsEvent.morningEarlyClose.titleZh, "今天先到這")
        XCTAssertEqual(AnalyticsEvent.morningEarlyCloseThenExpand.titleZh, "先到這後展開")
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.morningEarlyClose))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.morningEarlyCloseThenExpand))
        XCTAssertEqual(memory.events[0].properties["duration_sec"], "42")
        XCTAssertEqual(memory.events[0].properties["via"], "stage_a")
        XCTAssertEqual(memory.events[1].properties["via"], "glance_expand")
        let all = AnalyticsEvent.allCases.map(\.rawValue)
        XCTAssertTrue(all.contains("morning_early_close"))
        XCTAssertTrue(all.contains("morning_early_close_then_expand"))
    }

    func testMorningMidResumeAnalyticsHelpers() {
        AnalyticsService.shared.trackMorningMidResume(dayKey: "2026-12-30", hasScroll: true)
        AnalyticsService.shared.trackMorningMidResumeDismiss(dayKey: "2026-12-30", via: "auto_fade")
        XCTAssertEqual(memory.count(of: .morningMidResume), 1)
        XCTAssertEqual(memory.count(of: .morningMidResumeDismiss), 1)
        XCTAssertEqual(AnalyticsEvent.morningMidResume.rawValue, "morning_mid_resume")
        XCTAssertEqual(AnalyticsEvent.morningMidResumeDismiss.rawValue, "morning_mid_resume_dismiss")
        XCTAssertEqual(AnalyticsEvent.morningMidResume.titleZh, "接著剛才")
        XCTAssertEqual(AnalyticsEvent.morningMidResumeDismiss.titleZh, "關閉接著剛才")
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.morningMidResume))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.morningMidResumeDismiss))
        XCTAssertEqual(memory.events[0].properties["has_scroll"], "true")
        XCTAssertEqual(memory.events[0].properties["day_key"], "2026-12-30")
        XCTAssertNil(memory.events[0].properties["headline"])
        XCTAssertNil(memory.events[0].properties["content"])
        XCTAssertEqual(memory.events[1].properties["via"], "auto_fade")
        let all = AnalyticsEvent.allCases.map(\.rawValue)
        XCTAssertTrue(all.contains("morning_mid_resume"))
        XCTAssertTrue(all.contains("morning_mid_resume_dismiss"))
    }

    func testPushPostAllowConfirmAnalyticsHelpers() {
        AnalyticsService.shared.trackPushPostAllowConfirmShown(eligibleDayKey: "2027-01-01")
        AnalyticsService.shared.trackPushPostAllowConfirmDismissed()
        AnalyticsService.shared.trackPushPostAllowConfirmOpenPrefs()
        AnalyticsService.shared.trackPushPostAllowConfirmDisableGuidance()
        XCTAssertEqual(memory.count(of: .pushPostAllowConfirmShown), 1)
        XCTAssertEqual(memory.count(of: .pushPostAllowConfirmDismissed), 1)
        XCTAssertEqual(memory.count(of: .pushPostAllowConfirmOpenPrefs), 1)
        XCTAssertEqual(memory.count(of: .pushPostAllowConfirmDisableGuidance), 1)
        XCTAssertEqual(AnalyticsEvent.pushPostAllowConfirmShown.titleZh, "顯示就這樣提醒你")
        XCTAssertEqual(AnalyticsEvent.pushPostAllowConfirmDismissed.titleZh, "關閉就這樣提醒你")
        XCTAssertEqual(AnalyticsEvent.pushPostAllowConfirmOpenPrefs.titleZh, "從就這樣提醒你開通知設定")
        XCTAssertEqual(AnalyticsEvent.pushPostAllowConfirmDisableGuidance.titleZh, "先不要晨間指引")
        XCTAssertEqual(memory.events[0].properties["eligible_day_key"], "2027-01-01")
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.pushPostAllowConfirmShown))
    }

    func testOnboardingWowAnalyticsHelpers() {
        AnalyticsService.shared.trackOnboardingWowShown(identity: "壬水 · 紫微天府")
        AnalyticsService.shared.trackOnboardingToDailyTap()
        AnalyticsService.shared.trackOnboardingWowSkippedSecondary()
        XCTAssertEqual(memory.count(of: .onboardingWowShown), 1)
        XCTAssertEqual(memory.count(of: .onboardingToDailyTap), 1)
        XCTAssertEqual(memory.count(of: .onboardingWowSkippedSecondary), 1)
        XCTAssertEqual(memory.events[1].properties["destination"], "daily")
        XCTAssertEqual(memory.events[1].properties["source"], "onboarding_wow")
        // Identity string itself must not be logged as PII.
        XCTAssertNil(memory.events[0].properties["identity"])
        XCTAssertEqual(memory.events[0].properties["has_ming_gong"], "true")
    }

    func testEveningWindDownAnalyticsHelpers() {
        AnalyticsService.shared.trackEveningWindDownShown(dayKey: "2026-10-13")
        AnalyticsService.shared.trackEveningJournalSaved(dayKey: "2026-10-13")
        XCTAssertEqual(memory.count(of: .eveningWindDownShown), 1)
        XCTAssertEqual(memory.count(of: .eveningJournalSaved), 1)
        XCTAssertEqual(memory.events.first?.properties["day_key"], "2026-10-13")
        XCTAssertEqual(memory.events.last?.properties["shared"], "false")
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.eveningWindDownShown))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.eveningJournalSaved))
    }

    func testEveningCompleteAnalyticsHelpers() {
        AnalyticsService.shared.trackEveningComplete(dayKey: "2026-11-16", via: "save_note")
        AnalyticsService.shared.trackEveningSnooze(dayKey: "2026-11-16")
        AnalyticsService.shared.trackEveningSkip(dayKey: "2026-11-16")
        AnalyticsService.shared.trackEveningReopenGlance(expanded: true)
        XCTAssertEqual(memory.count(of: .eveningComplete), 1)
        XCTAssertEqual(memory.count(of: .eveningSnooze), 1)
        XCTAssertEqual(memory.count(of: .eveningSkip), 1)
        XCTAssertEqual(memory.count(of: .eveningReopenGlance), 1)
        XCTAssertEqual(memory.events[0].properties["via"], "save_note")
        XCTAssertEqual(memory.events[3].properties["expanded"], "true")
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.eveningComplete))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.eveningReopenGlance))
    }

    func testWelcomeBackAnalyticsHelpers() {
        AnalyticsService.shared.trackWelcomeBackShown(quietDays: 2)
        AnalyticsService.shared.trackWelcomeBackContinue(quietDays: 2)
        XCTAssertEqual(memory.count(of: .welcomeBackShown), 1)
        XCTAssertEqual(memory.count(of: .welcomeBackContinue), 1)
        XCTAssertEqual(memory.events.first?.properties["quiet_days"], "2")
        XCTAssertEqual(memory.events.last?.properties["destination"], "daily")
    }

    func testLongGapReentryAnalyticsHelpers() {
        AnalyticsService.shared.trackLongGapReentryShown(silenceDays: 21)
        AnalyticsService.shared.trackLongGapReentryContinue(silenceDays: 21)
        XCTAssertEqual(memory.count(of: .longGapReentryShown), 1)
        XCTAssertEqual(memory.count(of: .longGapReentryContinue), 1)
        XCTAssertEqual(memory.events.first?.properties["silence_days"], "21")
        XCTAssertEqual(memory.events.last?.properties["destination"], "daily")
        XCTAssertEqual(AnalyticsEvent.longGapReentryShown.rawValue, "long_gap_reentry_shown")
        XCTAssertEqual(AnalyticsEvent.longGapReentryContinue.rawValue, "long_gap_reentry_continue")
    }

    func testMidQuietReentryAnalyticsHelpers() {
        AnalyticsService.shared.trackMidQuietReentryShown(silenceDays: 10)
        AnalyticsService.shared.trackMidQuietReentryContinue(silenceDays: 10)
        AnalyticsService.shared.trackMidQuietReentryDismiss()
        XCTAssertEqual(memory.count(of: .midQuietReentryShown), 1)
        XCTAssertEqual(memory.count(of: .midQuietReentryContinue), 1)
        XCTAssertEqual(memory.count(of: .midQuietReentryDismiss), 1)
        XCTAssertEqual(memory.events.first?.properties["silence_days"], "10")
        XCTAssertEqual(memory.events[1].properties["destination"], "daily")
        XCTAssertEqual(AnalyticsEvent.midQuietReentryShown.rawValue, "mid_quiet_reentry_shown")
        XCTAssertEqual(AnalyticsEvent.midQuietReentryContinue.rawValue, "mid_quiet_reentry_continue")
        XCTAssertEqual(AnalyticsEvent.midQuietReentryDismiss.rawValue, "mid_quiet_reentry_dismiss")
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.midQuietReentryShown))
    }

    func testPauseResumeAnalyticsHelpers() {
        AnalyticsService.shared.trackPauseResumeShown()
        AnalyticsService.shared.trackPauseResumeContinue()
        AnalyticsService.shared.trackPauseResumeDismiss()
        XCTAssertEqual(memory.count(of: .pauseResumeShown), 1)
        XCTAssertEqual(memory.count(of: .pauseResumeContinue), 1)
        XCTAssertEqual(memory.count(of: .pauseResumeDismiss), 1)
        XCTAssertEqual(AnalyticsEvent.pauseResumeShown.rawValue, "pause_resume_shown")
        XCTAssertEqual(AnalyticsEvent.pauseResumeContinue.rawValue, "pause_resume_continue")
        XCTAssertEqual(AnalyticsEvent.pauseResumeDismiss.rawValue, "pause_resume_dismiss")
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.pauseResumeShown))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.pauseResumeContinue))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.pauseResumeDismiss))
    }

    func testColdOpenLandedDailyAnalyticsHelper() {
        AnalyticsService.shared.trackColdOpenLandedDaily(daypart: "morning", viaNotification: false)
        XCTAssertEqual(memory.count(of: .coldOpenLandedDaily), 1)
        XCTAssertEqual(memory.events.first?.properties["daypart"], "morning")
        XCTAssertEqual(memory.events.first?.properties["via_notification"], "false")
        XCTAssertEqual(AnalyticsEvent.coldOpenLandedDaily.rawValue, "cold_open_landed_daily")
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.coldOpenLandedDaily))
    }

    func testEveningSoftEnableAnalyticsOutsideCoreFunnel() {
        AnalyticsService.shared.trackEveningSoftEnableShown(trigger: "ritual_complete")
        AnalyticsService.shared.trackEveningSoftEnableAccept(eveningHour: 20)
        AnalyticsService.shared.trackEveningSoftEnableDecline()
        AnalyticsService.shared.trackEveningColdOpen(daypart: "evening")

        XCTAssertEqual(memory.count(of: .eveningSoftEnableShown), 1)
        XCTAssertEqual(memory.count(of: .eveningSoftEnableAccept), 1)
        XCTAssertEqual(memory.count(of: .eveningSoftEnableDecline), 1)
        XCTAssertEqual(memory.count(of: .eveningColdOpen), 1)
        XCTAssertEqual(AnalyticsEvent.eveningSoftEnableShown.rawValue, "evening_soft_enable_shown")
        XCTAssertEqual(AnalyticsEvent.eveningSoftEnableAccept.rawValue, "evening_soft_enable_accept")
        XCTAssertEqual(AnalyticsEvent.eveningSoftEnableDecline.rawValue, "evening_soft_enable_decline")
        XCTAssertEqual(AnalyticsEvent.eveningColdOpen.rawValue, "evening_cold_open")
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.eveningSoftEnableShown))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.eveningSoftEnableAccept))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.eveningSoftEnableDecline))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.eveningColdOpen))
    }

    func testDailyLessonAnalyticsHelpers() {
        AnalyticsService.shared.trackDailyLessonOpen(
            lessonId: "stem.壬",
            kind: "ganzhi",
            term: "壬"
        )
        AnalyticsService.shared.trackDailyLessonComplete(
            lessonId: "stem.壬",
            kind: "ganzhi",
            term: "壬"
        )
        XCTAssertEqual(memory.count(of: .dailyLessonOpen), 1)
        XCTAssertEqual(memory.count(of: .dailyLessonComplete), 1)
        XCTAssertEqual(memory.events.first?.properties["surface"], "daily")
        XCTAssertEqual(memory.events.first?.properties["lesson_id"], "stem.壬")
        XCTAssertEqual(memory.events.last?.properties["term"], "壬")
    }

    func testWidgetTapHelper() {
        AnalyticsService.shared.trackWidgetTap(family: "systemMedium", isStale: true)
        XCTAssertEqual(memory.count(of: .widgetTap), 1)
        XCTAssertEqual(memory.events.first?.properties["destination"], "daily")
        XCTAssertEqual(memory.events.first?.properties["is_stale"], "true")
        XCTAssertEqual(memory.events.first?.properties["family"], "systemMedium")
    }

    func testMorningRitualTapHelper() {
        AnalyticsService.shared.trackMorningRitualTap(phase: "ready", hasIdentity: true)
        XCTAssertEqual(memory.count(of: .morningRitualTap), 1)
        XCTAssertEqual(memory.events.first?.properties["destination"], "daily")
        XCTAssertEqual(memory.events.first?.properties["phase"], "ready")
    }

    func testMorningRitualCompleteHelper() {
        AnalyticsService.shared.trackMorningRitualComplete(durationSec: 42, usedExplicitDone: true)
        XCTAssertEqual(memory.count(of: .morningRitualComplete), 1)
        XCTAssertEqual(memory.events.first?.properties["duration_sec"], "42")
        XCTAssertEqual(memory.events.first?.properties["used_explicit_done"], "true")
        XCTAssertEqual(memory.events.first?.properties["surface"], "daily")
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.morningRitualComplete))
    }

    func testTrackSignupIdentifiesUser() {
        AnalyticsService.shared.trackSignup(userId: "user-42", isNew: true)
        XCTAssertEqual(memory.identifiedUserId, "user-42")
        XCTAssertEqual(memory.count(of: .signup), 1)
        XCTAssertEqual(memory.events.first?.properties["is_new"], "true")
    }

    func testTrackBirthSubmit() {
        AnalyticsService.shared.trackBirthSubmit(calendarKind: "solar", precision: "exact")
        XCTAssertEqual(memory.count(of: .birthSubmit), 1)
        XCTAssertEqual(memory.events.first?.properties["calendar_kind"], "solar")
    }

    func testChartToggleEmitsBaziAndZiwei() {
        let store = ChartSystemStore(selected: .bazi)
        store.select(.ziwei)
        store.select(.bazi)
        XCTAssertEqual(memory.count(of: .chartViewZiwei), 1)
        XCTAssertEqual(memory.count(of: .chartViewBazi), 1)
        // No-op when same system re-selected.
        store.select(.bazi)
        XCTAssertEqual(memory.count(of: .chartViewBazi), 1)
    }

    func testTrackCurrentChartViewOnLand() {
        let store = ChartSystemStore(selected: .ziwei)
        store.trackCurrentChartView()
        XCTAssertEqual(memory.count(of: .chartViewZiwei), 1)
    }

    func testDailyOpenPushFriendPaywallHelpers() {
        AnalyticsService.shared.trackDailyOpen(source: "tab")
        AnalyticsService.shared.trackPushOptIn(granted: true)
        AnalyticsService.shared.trackFriendAdd(method: "username")
        AnalyticsService.shared.trackPaywallView(feature: "full_timelines")
        XCTAssertEqual(memory.count(of: .dailyOpen), 1)
        XCTAssertEqual(memory.count(of: .pushOptIn), 1)
        XCTAssertEqual(memory.count(of: .friendAdd), 1)
        XCTAssertEqual(memory.count(of: .paywallView), 1)
        XCTAssertEqual(memory.events.last?.properties["feature"], "full_timelines")
    }

    // MARK: - AC: Mixpanel wired

    func testMixpanelClientRemoteWiredWhenTokenPresent() {
        let client = MixpanelHTTPClient(token: "mp_test_token")
        XCTAssertEqual(client.providerName, "mixpanel")
        XCTAssertTrue(client.isRemoteWired)
        XCTAssertEqual(MixpanelHTTPClient.trackURL.host, "api.mixpanel.com")
    }

    func testMixpanelClientNotWiredWhenTokenEmpty() {
        let client = MixpanelHTTPClient(token: "  ")
        XCTAssertFalse(client.isRemoteWired)
        // Must not crash / network when empty.
        client.track(event: .signup, properties: [:])
    }

    func testCompositeIncludesMixpanelProviderName() {
        let composite = CompositeAnalyticsClient(clients: [
            MixpanelHTTPClient(token: "tok"),
            memory,
        ])
        XCTAssertTrue(composite.providerName.contains("mixpanel"))
        XCTAssertTrue(composite.isRemoteWired)
        composite.track(event: .dailyOpen, properties: [:])
        XCTAssertEqual(memory.count(of: .dailyOpen), 1)
    }

    func testInfoPlistDeclaresMixpanelTokenKey() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let plist = root
            .appendingPathComponent("NorthStar/Info.plist")
        let data = try Data(contentsOf: plist)
        let text = String(data: data, encoding: .utf8) ?? ""
        XCTAssertTrue(text.contains("MIXPANEL_TOKEN"))
    }

    // MARK: - AC: Dashboard D7 / DAU-MAU / dual-toggle

    func testCoreGrowthDashboardHasRequiredMetrics() {
        let dash = AnalyticsDashboard.coreGrowth
        let ids = dash.metrics.map(\.id)
        XCTAssertEqual(Set(ids), Set(AnalyticsDashboard.requiredMetricIds))
        XCTAssertTrue(ids.contains("d7_retention"))
        XCTAssertTrue(ids.contains("dau_mau"))
        XCTAssertTrue(ids.contains("dual_toggle_usage"))

        let dual = dash.metrics.first { $0.id == "dual_toggle_usage" }!
        XCTAssertTrue(dual.primaryEvents.contains("chart_view_bazi"))
        XCTAssertTrue(dual.primaryEvents.contains("chart_view_ziwei"))
    }

    func testDashboardJSONOnDiskMatchesSwiftSpec() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let jsonURL = root
            .appendingPathComponent("docs/analytics/core_funnel_dashboard.json")
        let data = try Data(contentsOf: jsonURL)
        let obj = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        XCTAssertEqual(obj?["id"] as? String, AnalyticsDashboard.coreGrowth.id)
        XCTAssertEqual(obj?["provider"] as? String, "mixpanel")
        let metrics = obj?["metrics"] as? [[String: Any]] ?? []
        let ids = Set(metrics.compactMap { $0["id"] as? String })
        XCTAssertEqual(ids, Set(AnalyticsDashboard.requiredMetricIds))
        let events = obj?["core_events"] as? [String] ?? []
        XCTAssertEqual(Set(events), Set(AnalyticsEvent.coreFunnel.map(\.rawValue)))
    }

    func testMorningCueAnalyticsHelpers() {
        AnalyticsService.shared.trackMorningCueSet(cue: "咖啡", surface: "settings")
        AnalyticsService.shared.trackMorningCueHomeTap(cue: "咖啡")
        AnalyticsService.shared.trackMorningCueCleared(surface: "settings")
        AnalyticsService.shared.trackMorningCueSet(cue: "午休伸展", surface: "soft_sheet")

        XCTAssertEqual(memory.count(of: .morningCueSet), 2)
        XCTAssertEqual(memory.count(of: .morningCueHomeTap), 1)
        XCTAssertEqual(memory.count(of: .morningCueCleared), 1)

        let presetEvent = memory.events.first { $0.name == AnalyticsEvent.morningCueSet.rawValue }
        XCTAssertEqual(presetEvent?.properties["source"], "preset")
        XCTAssertEqual(presetEvent?.properties["preset"], "咖啡")
        XCTAssertNil(presetEvent?.properties["cue_hash"])

        let customEvent = memory.events.last { $0.name == AnalyticsEvent.morningCueSet.rawValue }
        XCTAssertEqual(customEvent?.properties["source"], "custom")
        XCTAssertEqual(customEvent?.properties["cue_len"], "4")
        XCTAssertNotNil(customEvent?.properties["cue_hash"])
        // Never leak raw free-text into analytics props.
        XCTAssertFalse(customEvent?.properties.values.contains("午休伸展") ?? true)

        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.morningCueSet))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.morningCueCleared))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.morningCueHomeTap))
    }

    func testHepanWhyAnalyticsHelpers() {
        AnalyticsService.shared.trackHepanWhyOpen(friendId: "u1", lens: "友情", dualShown: true)
        AnalyticsService.shared.trackHepanWhyDualShown(friendId: "u1", lens: "友情")
        AnalyticsService.shared.trackHepanWhyComplete(friendId: "u1", lens: "友情")
        XCTAssertEqual(memory.count(of: .hepanWhyOpen), 1)
        XCTAssertEqual(memory.count(of: .hepanWhyDualShown), 1)
        XCTAssertEqual(memory.count(of: .hepanWhyComplete), 1)
        XCTAssertEqual(memory.events.first?.properties["dual_shown"], "1")
        XCTAssertEqual(memory.events.first?.properties["surface"], "hepan")
        XCTAssertEqual(AnalyticsEvent.hepanWhyOpen.rawValue, "hepan_why_open")
        XCTAssertEqual(AnalyticsEvent.hepanWhyComplete.rawValue, "hepan_why_complete")
        XCTAssertEqual(AnalyticsEvent.hepanWhyDualShown.rawValue, "hepan_why_dual_shown")
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.hepanWhyOpen))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.hepanWhyComplete))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.hepanWhyDualShown))
    }

    func testWenguAnalyticsHelpers() {
        AnalyticsService.shared.trackWenguShown(termId: "ziwei.sihua.化忌")
        AnalyticsService.shared.trackWenguOpen(termId: "ziwei.sihua.化忌")
        AnalyticsService.shared.trackWenguReturnDaily(termId: "ziwei.sihua.化忌")
        XCTAssertEqual(memory.count(of: .wenguShown), 1)
        XCTAssertEqual(memory.count(of: .wenguOpen), 1)
        XCTAssertEqual(memory.count(of: .wenguReturnDaily), 1)
        XCTAssertEqual(memory.events.first?.properties["term_id"], "ziwei.sihua.化忌")
        XCTAssertEqual(memory.events.first?.properties["surface"], "daily")
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.wenguShown))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.wenguOpen))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.wenguReturnDaily))
    }

    func testMorningSeedAnalyticsHelpers() {
        AnalyticsService.shared.trackMorningSeedSet(text: "明天想慢一點", surface: "evening")
        AnalyticsService.shared.trackMorningSeedShown(lengthBucket: "1-10")
        AnalyticsService.shared.trackMorningSeedDismissed(lengthBucket: "1-10")
        AnalyticsService.shared.trackMorningSeedCleared(surface: "settings")
        XCTAssertEqual(memory.count(of: .morningSeedSet), 1)
        XCTAssertEqual(memory.count(of: .morningSeedShown), 1)
        XCTAssertEqual(memory.count(of: .morningSeedDismissed), 1)
        XCTAssertEqual(memory.count(of: .morningSeedCleared), 1)
        let setEvent = memory.events.first { $0.name == AnalyticsEvent.morningSeedSet.rawValue }
        XCTAssertEqual(setEvent?.properties["length_bucket"], "1-10")
        XCTAssertEqual(setEvent?.properties["surface"], "evening")
        XCTAssertNil(setEvent?.properties["text"])
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.morningSeedSet))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.morningSeedShown))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.morningSeedDismissed))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.morningSeedCleared))
    }

    func testMorningRevealStagedAnalyticsHelpers() {
        AnalyticsService.shared.trackMorningStagedOpen(dayKey: "2026-12-16")
        AnalyticsService.shared.trackMorningStageBExpand(dayKey: "2026-12-16")
        AnalyticsService.shared.trackMorningStageBScroll(dayKey: "2026-12-16")
        XCTAssertEqual(memory.count(of: .morningStagedOpen), 1)
        XCTAssertEqual(memory.count(of: .morningStageBExpand), 1)
        XCTAssertEqual(memory.count(of: .morningStageBScroll), 1)
        let open = memory.events.first { $0.name == AnalyticsEvent.morningStagedOpen.rawValue }
        XCTAssertEqual(open?.properties["day_key"], "2026-12-16")
        XCTAssertEqual(open?.properties["surface"], "daily")
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.morningStagedOpen))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.morningStageBExpand))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.morningStageBScroll))
    }

    func testDailyLineBookmarkAnalyticsHelpers() {
        AnalyticsService.shared.trackDailyLineBookmarkSet(
            line: "今天先慢一點。",
            dayKey: "2026-12-20"
        )
        AnalyticsService.shared.trackDailyLineBookmarkCleared(dayKey: "2026-12-20")
        AnalyticsService.shared.trackDailyLineBookmarkReshown(
            line: "今天先慢一點。",
            dayKey: "2026-12-20"
        )
        XCTAssertEqual(memory.count(of: .dailyLineBookmarkSet), 1)
        XCTAssertEqual(memory.count(of: .dailyLineBookmarkCleared), 1)
        XCTAssertEqual(memory.count(of: .dailyLineBookmarkReshown), 1)
        let setEvent = memory.events.first {
            $0.name == AnalyticsEvent.dailyLineBookmarkSet.rawValue
        }
        XCTAssertEqual(setEvent?.properties["length_bucket"], "1-20")
        XCTAssertEqual(setEvent?.properties["day_key"], "2026-12-20")
        XCTAssertEqual(setEvent?.properties["surface"], "daily")
        XCTAssertNil(setEvent?.properties["text"])
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.dailyLineBookmarkSet))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.dailyLineBookmarkCleared))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.dailyLineBookmarkReshown))
    }

    func testDailyCarryAnalyticsHelpers() {
        AnalyticsService.shared.trackDailyCarrySet(itemId: "choose-0", dayKey: "2027-01-02")
        AnalyticsService.shared.trackDailyCarryCleared(dayKey: "2027-01-02")
        AnalyticsService.shared.trackDailyCarryGlanceShown(
            itemId: "choose-0",
            dayKey: "2027-01-02"
        )
        XCTAssertEqual(memory.count(of: .dailyCarrySet), 1)
        XCTAssertEqual(memory.count(of: .dailyCarryCleared), 1)
        XCTAssertEqual(memory.count(of: .dailyCarryGlanceShown), 1)
        let setEvent = memory.events.first {
            $0.name == AnalyticsEvent.dailyCarrySet.rawValue
        }
        XCTAssertEqual(setEvent?.properties["item_id"], "choose-0")
        XCTAssertEqual(setEvent?.properties["day_key"], "2027-01-02")
        XCTAssertEqual(setEvent?.properties["surface"], "daily")
        XCTAssertNil(setEvent?.properties["phrase"])
        XCTAssertNil(setEvent?.properties["completion_rate"])
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.dailyCarrySet))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.dailyCarryCleared))
        XCTAssertFalse(AnalyticsEvent.coreFunnel.contains(.dailyCarryGlanceShown))
    }

    func testCallSitesReferenceAnalyticsHelpers() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let pairs: [(String, String)] = [
            ("NorthStar/App/AppEnvironment.swift", "trackSignup"),
            ("NorthStar/Views/OnboardingView.swift", "trackBirthSubmit"),
            ("NorthStar/Navigation/ChartSystemStore.swift", "trackChartView"),
            ("NorthStar/Views/DailyHomeView.swift", "trackDailyOpen"),
            ("NorthStar/Services/PushNotificationService.swift", "trackPushOptIn"),
            ("NorthStar/Views/MatchHomeView.swift", "trackFriendAdd"),
            ("NorthStar/Views/SoftPaywallView.swift", "trackPaywallView"),
            ("NorthStar/NorthStarApp.swift", "AnalyticsService.bootstrap"),
        ]
        for (rel, needle) in pairs {
            let text = try String(
                contentsOf: root.appendingPathComponent(rel),
                encoding: .utf8
            )
            XCTAssertTrue(text.contains(needle), "\(rel) should call \(needle)")
        }
    }
}
