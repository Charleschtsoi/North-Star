import Foundation

/// Core product funnel + retention events (NS-50 / Product Spec §9).
///
/// Names are snake_case so Mixpanel / Amplitude dashboards stay stable across clients.
enum AnalyticsEvent: String, CaseIterable, Sendable {
    /// Sign in with Apple succeeded (new or returning).
    case signup
    /// Birth data submitted during onboarding (定盤 / reveal begin).
    case birthSubmit = "birth_submit"
    /// User viewed 八字 chart surface (命盤 toggle or land).
    case chartViewBazi = "chart_view_bazi"
    /// User viewed 紫微 chart surface (命盤 toggle or land).
    case chartViewZiwei = "chart_view_ziwei"
    /// Daily fortune tab opened / appeared.
    case dailyOpen = "daily_open"
    /// User opted into morning push (APNs / local reminder path).
    case pushOptIn = "push_opt_in"
    /// Friend invite / add succeeded on 合盤.
    case friendAdd = "friend_add"
    /// Soft paywall sheet presented.
    case paywallView = "paywall_view"
    /// Home morning ritual CTA tapped (NS-60; retention signal tied to NS-50).
    case morningRitualTap = "morning_ritual_tap"
    /// One-tap mute 24h from notification action (NS-61).
    case pushMute24h = "push_mute_24h"
    /// User disabled daily push; optional reason property (NS-61).
    case pushOptOut = "push_opt_out"
    /// Home / Lock Screen widget tapped → Daily (NS-62).
    case widgetTap = "widget_tap"
    /// Daily 「今日一識」 micro-lesson opened / surfaced (NS-64).
    case dailyLessonOpen = "daily_lesson_open"
    /// Daily 「今日一識」 primary CTA completed (NS-64).
    case dailyLessonComplete = "daily_lesson_complete"
    /// Welcome-back sheet shown after quiet period (NS-65).
    case welcomeBackShown = "welcome_back_shown"
    /// Welcome-back primary CTA → Daily (NS-65).
    case welcomeBackContinue = "welcome_back_continue"
    /// Evening wind-down card surfaced on Daily (NS-66).
    case eveningWindDownShown = "evening_wind_down_shown"
    /// Private evening journal note saved locally (NS-66).
    case eveningJournalSaved = "evening_journal_saved"
    /// 合盤 「今日可聊」 prompts surfaced on compatibility detail (NS-67).
    case hepanPromptView = "hepan_prompt_view"
    /// User shared optional conversation-starter text (NS-67).
    case hepanPromptShare = "hepan_prompt_share"
    /// Explore path lesson opened (NS-68).
    case exploreLessonOpen = "explore_lesson_open"
    /// Explore path lesson marked 「學完了」 (NS-68).
    case exploreLessonComplete = "explore_lesson_complete"
    /// Explore lesson secondary CTA → 命盤 (NS-68).
    case exploreLessonToChart = "explore_lesson_to_chart"
    /// Chart detail sheet CTA → Explore learn surface (NS-69).
    case chartToExplore = "chart_to_explore"
    /// Explore 「回到我的盤」 restores chart mode + highlight (NS-69).
    case exploreToChart = "explore_to_chart"
    /// Dual-system explain toggle 「八字怎麼說 / 紫微怎麼說」 (NS-69; once per key).
    case dualExplainToggle = "dual_explain_toggle"
    /// Intentional Pause started from Profile (NS-70).
    case pauseStarted = "pause_started"
    /// Pause ended (auto expiry or early resume) (NS-70).
    case pauseEnded = "pause_ended"
    /// User tapped 提早恢復 while Pause was active (NS-70).
    case pauseEarlyResume = "pause_early_resume"
    /// Post-Pause 「暫停結束」 resume sheet shown (NS-124).
    case pauseResumeShown = "pause_resume_shown"
    /// Post-Pause primary CTA → today's Daily (NS-124).
    case pauseResumeContinue = "pause_resume_continue"
    /// Post-Pause sheet dismissed / 「稍後」 (NS-124).
    case pauseResumeDismiss = "pause_resume_dismiss"
    /// Long-gap episodic re-entry sheet shown (≥14 quiet days) (NS-71).
    case longGapReentryShown = "long_gap_reentry_shown"
    /// Long-gap primary CTA → today's Daily (NS-71).
    case longGapReentryContinue = "long_gap_reentry_continue"
    /// Mid-quiet 「今天就好」 re-entry sheet shown (~7–13 quiet days) (NS-139).
    case midQuietReentryShown = "mid_quiet_reentry_shown"
    /// Mid-quiet primary CTA → today's Daily (NS-139).
    case midQuietReentryContinue = "mid_quiet_reentry_continue"
    /// Mid-quiet sheet dismissed / 「稍後」 (NS-139).
    case midQuietReentryDismiss = "mid_quiet_reentry_dismiss"
    /// Morning cold/warm open landed on 每日 via daypart default (NS-77).
    case coldOpenLandedDaily = "cold_open_landed_daily"
    /// Morning ritual marked 「今日已讀」 for the local day (NS-78).
    case morningRitualComplete = "morning_ritual_complete"
    /// Soft-ask sheet shown after first 每日 value (NS-86).
    case softAskShown = "soft_ask_shown"
    /// Soft-ask primary CTA 「開啟晨間提醒」 (NS-86).
    case softAskAccepted = "soft_ask_accepted"
    /// Soft-ask secondary 「稍後」 — leaves notDetermined (NS-86).
    case softAskDeferred = "soft_ask_deferred"
    /// OS notification permission granted after soft-ask Allow (NS-86).
    case osPermissionGranted = "os_permission_granted"
    /// OS notification permission denied after soft-ask Allow (NS-86).
    case osPermissionDenied = "os_permission_denied"
    /// Profile intentional toggle opened Settings recovery while denied (NS-86).
    case settingsRecoveryOpened = "settings_recovery_opened"
    /// User set morning ritual send clock (NS-87); property `hour_bucket`.
    case pushSendTimeSet = "push_send_time_set"
    /// Local / remote schedule refreshed for morning ritual clock (NS-87).
    case pushScheduledAt = "push_scheduled_at"
    /// Daily weather meter tapped for why-line (NS-88).
    case dailyScoreTap = "daily_score_tap"
    /// Daily focus weather domain surfaced (NS-88).
    case dailyScoreFocusView = "daily_score_focus_view"
    /// Daily agency option row tapped for why-line (NS-89).
    case dailyAgencyTap = "daily_agency_tap"
    /// 合盤 invite minted / shared (NS-90).
    case hepanInviteSent = "hepan_invite_sent"
    /// Invitee accepted consent-first invite (NS-90).
    case hepanInviteAccepted = "hepan_invite_accepted"
    /// Invite expired (quiet; no guilt nudge) (NS-90).
    case hepanInviteExpired = "hepan_invite_expired"
    /// 解除合盤 confirm sheet opened (NS-146).
    case hepanRevokeOpened = "hepan_revoke_opened"
    /// 解除合盤 confirmed — friendship ended (NS-146).
    case hepanRevokeConfirmed = "hepan_revoke_confirmed"
    /// 合盤 「難處天氣」 friction composition shown (NS-147).
    case hepanFrictionShown = "hepan_friction_shown"
    /// User tapped the friction 「可選」 care move (NS-147).
    case hepanFrictionOptionalMoveTapped = "hepan_friction_optional_move_tapped"
    /// 合盤 detail opened with a relationship lens (NS-91); property `lens`.
    case hepanLensView = "hepan_lens_view"
    /// User switched relationship lens in-session (NS-91); property `lens`.
    case hepanLensSwitch = "hepan_lens_switch"
    /// Onboarding climax (post-reveal wow) shown (NS-92).
    case onboardingWowShown = "onboarding_wow_shown"
    /// Primary 「看今日指引」 tapped on climax (NS-92).
    case onboardingToDailyTap = "onboarding_to_daily_tap"
    /// Secondary 「稍後再說」 on climax (NS-92).
    case onboardingWowSkippedSecondary = "onboarding_wow_skipped_secondary"
    /// Post-reveal 「兩種視角」 dual-lens beat shown (NS-136).
    case onboardingDualLensShown = "onboarding_dual_lens_shown"
    /// Optional 「先看八字」 peek from dual-lens beat (NS-136).
    case onboardingDualLensPeekBazi = "onboarding_dual_lens_peek_bazi"
    /// Optional 「先看紫微」 peek from dual-lens beat (NS-136).
    case onboardingDualLensPeekZwds = "onboarding_dual_lens_peek_zwds"
    /// Primary 「看看今日指引」 continued from dual-lens → NS-92 (NS-136).
    case onboardingDualLensContinued = "onboarding_dual_lens_continued"
    /// Onboarding 「排盤中」 anticipation wait shown (NS-150).
    case onboardingChartBuildingShown = "onboarding_chart_building_shown"
    /// Charts ready; property `ready_ms` elapsed wait (NS-150).
    case onboardingChartBuildingReadyMs = "onboarding_chart_building_ready_ms"
    /// Chart building failed — soft retry offered (NS-150).
    case onboardingChartBuildingFailed = "onboarding_chart_building_failed"
    /// Optional friends teaser skipped / primary path never forced friends (NS-93).
    case onboardingFriendsSkipped = "onboarding_friends_skipped"
    /// User chose 「邀請好友」 on optional teaser — still no contacts auto-ask (NS-93).
    case onboardingFriendsStarted = "onboarding_friends_started"
    /// Onboarding finish kept notification status notDetermined (no OS dialog) (NS-93).
    case onboardingOsPermissionBlocked = "onboarding_os_permission_blocked"
    /// First Explore open while lessons_completed == 0 (NS-94).
    case exploreFirstOpen = "explore_first_open"
    /// Landing primary 「學這一小步」 tapped (NS-94).
    case exploreLandingCta = "explore_landing_cta"
    /// Landing secondary 「稍後再說」 dismiss (NS-94).
    case exploreLandingDismiss = "explore_landing_dismiss"
    /// Daily jargon chip tapped → 「這是什麼」 sheet (NS-95).
    case dailyTermChipTap = "daily_term_chip_tap"
    /// Daily term explain sheet dismissed (NS-95).
    case dailyTermSheetDismiss = "daily_term_sheet_dismiss"
    /// Daily term sheet 「學多一點」 → Explore (NS-95).
    case dailyTermToExplore = "daily_term_to_explore"
    /// Soft widget-install education sheet shown after first Daily value (NS-96).
    case widgetEduShown = "widget_edu_shown"
    /// Widget education secondary 「稍後」 (NS-96).
    case widgetEduDismiss = "widget_edu_dismiss"
    /// Widget education primary 「我知道了」 (NS-96).
    case widgetEduDone = "widget_edu_done"
    /// Optional later — WidgetKit reports an active 北辰 configuration (NS-96).
    case widgetInstalled = "widget_installed"
    /// Evening soft-enable sheet shown after 「今日已讀」 (NS-97).
    case eveningSoftEnableShown = "evening_soft_enable_shown"
    /// Evening soft-enable accepted → NS-66 toggle ON (NS-97).
    case eveningSoftEnableAccept = "evening_soft_enable_accept"
    /// Evening soft-enable declined / dismissed (NS-97).
    case eveningSoftEnableDecline = "evening_soft_enable_decline"
    /// Cold/warm open landed on Daily in evening wind-down window (NS-97).
    case eveningColdOpen = "evening_cold_open"
    /// Evening wind-down marked 「今晚已收」 (NS-111).
    case eveningComplete = "evening_complete"
    /// Evening local notification snoozed once (NS-111).
    case eveningSnooze = "evening_snooze"
    /// Evening local notification skipped for tonight (NS-111).
    case eveningSkip = "evening_skip"
    /// Same-night re-open 「今晚已收」 glance shown (NS-111).
    case eveningReopenGlance = "evening_reopen_glance"
    /// Morning 「今日可做」 micro-intent surfaced on unread Daily (NS-112).
    case morningMicroIntentShown = "morning_micro_intent_shown"
    /// User tapped the single micro-intent chip (NS-112).
    case morningMicroIntentChosen = "morning_micro_intent_chosen"
    /// User skipped micro-intent via 「略過」 or 「今日已讀」 (NS-112).
    case morningMicroIntentSkipped = "morning_micro_intent_skipped"
    /// Same-day re-open 「已收到」 glance shown or expanded (NS-98).
    case sameDayReopenGlance = "same_day_reopen_glance"
    /// Unread Daily first-viewport skim impression (NS-99).
    case dailyFirstViewportImpression = "daily_first_viewport_impression"
    /// Quiet 「八字 · 紫微」 dual peek tap on Daily skim (NS-99).
    case dualPeekTap = "dual_peek_tap"
    /// Milliseconds until first guidance lead is ready (NS-99).
    case timeToFirstGuidanceMs = "time_to_first_guidance_ms"
    /// Morning nudge cancelled because ritual already done today (NS-100).
    case pushMorningSuppressedAlreadyDone = "push_morning_suppressed_already_done"
    /// Morning nudge banner suppressed while app is foreground (NS-100).
    case pushMorningSuppressedForeground = "push_morning_suppressed_foreground"
    /// Morning Daily nudge actually sent / presented (NS-100).
    case pushMorningSent = "push_morning_sent"
    /// Morning 「稍後再看」 snooze tapped (NS-143).
    case pushSnoozeTapped = "push_snooze_tapped"
    /// Morning snooze follow-up delivered (NS-143).
    case pushSnoozeDelivered = "push_snooze_delivered"
    /// Guidance send attempted Time Sensitive / Critical (NS-142 ops alert).
    case pushInterruptionLevelAlert = "push_interruption_level_alert"
    /// User tapped a morning / evening ritual push (NS-101).
    case pushTapped = "push_tapped"
    /// Daily 「何以如此」 provenance disclosure opened (NS-102).
    case dailyProvenanceOpen = "daily_provenance_open"
    /// 八字 grounding line visible inside provenance (NS-102).
    case dailyProvenanceBaziView = "daily_provenance_bazi_view"
    /// 紫微 grounding line visible inside provenance (NS-102).
    case dailyProvenanceZiweiView = "daily_provenance_ziwei_view"
    /// Soft share of 「今日一句」 tapped — opens system sheet (NS-103).
    case dailySoftShareTap = "daily_soft_share_tap"
    /// Soft share copied to clipboard (NS-103).
    case dailySoftShareCopy = "daily_soft_share_copy"
    /// Soft share sheet completed (NS-103).
    case dailySoftShareComplete = "daily_soft_share_complete"
    /// 合盤 soft invite sheet shown after first Daily value (NS-104).
    case hepanSoftInviteShown = "hepan_soft_invite_shown"
    /// Soft invite 「邀請」 → NS-90 invite composer (NS-104).
    case hepanSoftInviteAccept = "hepan_soft_invite_accept"
    /// Soft invite 「稍後」 / dismiss (NS-104).
    case hepanSoftInviteDismiss = "hepan_soft_invite_dismiss"
    /// 合盤 dual rhythm weather presentation viewed (NS-105).
    case hepanScoreView = "hepan_score_view"
    /// User expanded demoted numeric 「細節」 on 合盤 rhythm (NS-105).
    case hepanScoreDetailExpand = "hepan_score_detail_expand"
    /// Explore mid-lesson resume CTA surfaced (NS-106).
    case exploreResumeShown = "explore_resume_shown"
    /// Explore 「接著上次」 tapped (NS-106).
    case exploreResumeTap = "explore_resume_tap"
    /// Explore 「從頭再看」 tapped (NS-106).
    case exploreRestartTap = "explore_restart_tap"
    /// Explore in-lesson locate practice shown (NS-107).
    case exploreLocateShown = "explore_locate_shown"
    /// Explore locate correct tap / 「找到了」 (NS-107).
    case exploreLocateSuccess = "explore_locate_success"
    /// Explore locate 「先略過」 (NS-107).
    case exploreLocateSkip = "explore_locate_skip"
    /// Explore locate optional 「另一盤怎麼說」 peek (NS-107).
    case exploreLocateDualPeek = "explore_locate_dual_peek"
    /// Onboarding birth-time step chose 「時辰不詳 / 不確定」 (NS-108).
    case onboardingTimePrecisionUnknown = "onboarding_time_precision_unknown"
    /// Unknown-time path reached free 每日 via climax primary CTA (NS-108).
    case onboardingUnknownToDaily = "onboarding_unknown_to_daily"
    /// Soft 「稍後用定盤確認」 invite tapped (NS-108).
    case onboardingDingpanInviteTap = "onboarding_dingpan_invite_tap"
    /// Auth soft-ask sheet shown after first Daily value (NS-109).
    case authSoftAskShown = "auth_soft_ask_shown"
    /// Auth soft-ask 「使用 Apple 登入」 accepted (NS-109).
    case authSoftAskAccepted = "auth_soft_ask_accepted"
    /// Auth soft-ask 「稍後」 deferred (NS-109).
    case authSoftAskDeferred = "auth_soft_ask_deferred"
    /// Widget face shows today's fresh / read / paused payload (NS-110).
    case widgetFreshnessOk = "widget_freshness_ok"
    /// Widget face is waiting — no fresh today teaser (NS-110).
    case widgetStaleWaiting = "widget_stale_waiting"
    /// Widget deep link failed to land on Daily (NS-110).
    case widgetDeeplinkMiss = "widget_deeplink_miss"
    /// User set widget glance mode in Profile (NS-125); property `mode`.
    case widgetGlanceModeSet = "widget_glance_mode_set"
    /// Widget face rendered with mode dimension (NS-125); props `mode`, `face`.
    case widgetFaceRendered = "widget_face_rendered"
    /// Widget App Intent marked today’s guidance received (NS-138).
    case widgetMarkReceived = "widget_mark_received"
    /// Widget App Intent tapped when already received today (NS-138).
    case widgetMarkReceivedAlreadyDone = "widget_mark_received_already_done"
    /// In-app Daily rebound to a new local calendar day (NS-113).
    case dailyDayRollover = "daily_day_rollover"
    /// Consecutive morning ignores toward auto-cooldown (NS-114); property `streak`.
    case pushIgnoreStreak = "push_ignore_streak"
    /// Auto-entered morning push cooldown after N ignores (NS-114).
    case pushCooldownEntered = "push_cooldown_entered"
    /// Exited morning push cooldown on meaningful return (NS-114).
    case pushCooldownExited = "push_cooldown_exited"
    /// Purpose-driven category toggle in 我的 prefs (NS-115); props `category`, `state`.
    case pushCategoryToggled = "push_category_toggled"
    /// Soft paywall blocked mid free morning ritual (NS-116); assert 0 on happy path.
    case dailyPaywallBlockedMidRitual = "daily_paywall_blocked_mid_ritual"
    /// Optional soft upsell shown after 「今日已讀」 (NS-116).
    case dailySoftUpsellAfterComplete = "daily_soft_upsell_after_complete"
    /// Soft upsell dismissed / 「維持免費」 (NS-116).
    case dailySoftUpsellDismiss = "daily_soft_upsell_dismiss"
    /// Soft 「兩種天氣」 dual-lens painted on Daily (NS-117).
    case dailyDivergenceShown = "daily_divergence_shown"
    /// User focused the 八字 lens inside soft divergence (NS-117).
    case dailyDivergenceBaziFocus = "daily_divergence_bazi_focus"
    /// User focused the 紫微 lens inside soft divergence (NS-117).
    case dailyDivergenceZiweiFocus = "daily_divergence_ziwei_focus"
    /// Optional one-hop from soft divergence to 命盤 / provenance (NS-117).
    case dailyDivergenceChartHandoff = "daily_divergence_chart_handoff"
    /// 合盤 「今日相處」 detail glance painted (NS-118).
    case hepanTodayView = "hepan_today_view"
    /// Pair marked 「今日已收」 for the local day (NS-118).
    case hepanTodayComplete = "hepan_today_complete"
    /// List Friend-of-the-Day highlight dismissed / snoozed (NS-118).
    case hepanTodayListHighlightDismiss = "hepan_today_list_highlight_dismiss"
    /// 合盤 summary-scope detail painted (NS-119).
    case hepanVisibilityDefaultView = "hepan_visibility_default_view"
    /// One-sided 「互相可見命盤」 pending (NS-119).
    case hepanVisibilityOptInPending = "hepan_visibility_opt_in_pending"
    /// Mutual full-chart visibility enabled (NS-119).
    case hepanVisibilityMutualEnabled = "hepan_visibility_mutual_enabled"
    /// Full-chart opt-in revoked; friendship kept (NS-119).
    case hepanVisibilityRevoked = "hepan_visibility_revoked"
    /// Finite 「問問你的盤」 panel shown (NS-120).
    case chartQAShown = "chart_qa_shown"
    /// User submitted a finite chart Q&A question (NS-120); property `topic`.
    case chartQAAsk = "chart_qa_ask"
    /// Finite chart Q&A answer rendered online or offline (NS-120).
    case chartQAAnswer = "chart_qa_answer"
    /// Finite chart Q&A session reached turn cap / calm close (NS-120).
    case chartQADone = "chart_qa_done"
    /// Finite chart Q&A daily quota exhausted (NS-120).
    case chartQAQuota = "chart_qa_quota"
    /// Explore post-lesson 「下一個好奇」 card shown (NS-121).
    case exploreCuriosityShown = "explore_curiosity_shown"
    /// Explore curiosity 「明天來看看」 bookmark tapped (NS-121).
    case exploreCuriosityBookmark = "explore_curiosity_bookmark"
    /// Explore curiosity dismissed / farewell closed (NS-121).
    case exploreCuriosityDismiss = "explore_curiosity_dismiss"
    /// Explore dual-theme bridge card opened (NS-148).
    case exploreBridgeOpen = "explore_bridge_open"
    /// Explore bridge dual panels painted / finite complete (NS-148).
    case exploreBridgeComplete = "explore_bridge_complete"
    /// Explore bridge primary chart handoff / system toggle (NS-148).
    case exploreBridgeChartToggle = "explore_bridge_chart_toggle"
    /// Explore bridge adjacent nudge after explicit close (NS-148).
    case exploreBridgeNudgeShown = "explore_bridge_nudge_shown"
    /// Explore bridge soft return to Daily (NS-148).
    case exploreBridgeDailyReturn = "explore_bridge_daily_return"
    /// Explore micro-explain 「這一頁夠了」 finite close (NS-149).
    case explorePageClose = "explore_page_close"
    /// Explore optional 「下一個好奇」 accepted after close available (NS-149).
    case explorePageNudgeAccept = "explore_page_nudge_accept"
    /// Mid-onboarding draft persisted past Welcome (NS-122); property `step` only.
    case onboardingDraftSaved = "onboarding_draft_saved"
    /// Cold-launch resume surface shown for in-progress draft (NS-122).
    case onboardingResumeShown = "onboarding_resume_shown"
    /// User chose 「接著排盤」 on draft resume (NS-122).
    case onboardingResumeContinued = "onboarding_resume_continued"
    /// User chose 「重新開始」 and discarded draft (NS-122).
    case onboardingResumeRestarted = "onboarding_resume_restarted"
    /// 「排盤用性別」 step painted (NS-123); property `step`.
    case onboardingGenderShown = "onboarding_gender_shown"
    /// Gender choice selected for 大運 (NS-123); properties `step`, `value` (female|male).
    case onboardingGenderSelected = "onboarding_gender_selected"
    /// Birth-place city step painted (NS-137); property `step`.
    case onboardingCityShown = "onboarding_city_shown"
    /// Curated city selected from search or GPS nearest (NS-137); `city_id`, `precision`.
    case onboardingCitySelected = "onboarding_city_selected"
    /// Birth place skipped / unknown honesty path (NS-137).
    case onboardingCitySkipped = "onboarding_city_skipped"
    /// Optional 「用目前位置填入」 tapped (NS-137).
    case onboardingCityGPSTapped = "onboarding_city_gps_tapped"
    /// OS Location denied / unavailable for optional GPS fill (NS-137).
    case onboardingCityGPSDenied = "onboarding_city_gps_denied"
    /// Birth-date calendar system selected (NS-151); property `value` = solar|lunar.
    case onboardingCalendarSystemSelected = "onboarding_calendar_system_selected"
    /// 閏月 selected on 農曆 date step (NS-151); year/month only — no full birth PII.
    case onboardingLeapMonthUsed = "onboarding_leap_month_used"
    /// Soft 立春 note 「了解更多」 expanded (NS-151).
    case onboardingLichunNoteExpanded = "onboarding_lichun_note_expanded"
    /// Optional morning cue set in Settings or soft sheet (NS-126); no raw free-text.
    case morningCueSet = "morning_cue_set"
    /// Morning cue cleared — Home line removed (NS-126).
    case morningCueCleared = "morning_cue_cleared"
    /// Home CTA tapped while a cue is set (NS-126); hash/length only for custom.
    case morningCueHomeTap = "morning_cue_home_tap"
    /// Consecutive-day soft bridge 「昨日已收 · 今日新氣」 shown (NS-127); boolean props only.
    case morningConsecutiveBridgeShown = "morning_consecutive_bridge_shown"
    /// Device IANA timezone persisted / travel change detected (NS-128).
    case pushTZUpdated = "push_tz_updated"
    /// Morning fire deferred for quiet hours / low-confidence TZ (NS-128).
    case pushDeferredQuietHours = "push_deferred_quiet_hours"
    /// Ritual local day-key used for morning send idempotency (NS-128).
    case pushRitualDayKey = "push_ritual_day_key"
    /// Normalized notification auth status (NS-129); property `status`.
    case pushAuthStatus = "push_auth_status"
    /// Provisional quiet trial granted after first Daily value (NS-129).
    case pushProvisionalGranted = "push_provisional_granted"
    /// Soft-ask upgrade sheet shown while provisional (NS-129).
    case pushUpgradeSoftAskShown = "push_upgrade_soft_ask_shown"
    /// User accepted provisional → lock-screen upgrade (NS-129).
    case pushUpgradeSoftAskAccepted = "push_upgrade_soft_ask_accepted"
    /// User declined provisional upgrade soft-ask (NS-129).
    case pushUpgradeSoftAskDeclined = "push_upgrade_soft_ask_declined"
    /// NS-156 — post-Allow 「就這樣提醒你」 confirmation shown once per install.
    case pushPostAllowConfirmShown = "push_post_allow_confirm_shown"
    /// NS-156 — user dismissed with 「知道了」.
    case pushPostAllowConfirmDismissed = "push_post_allow_confirm_dismissed"
    /// NS-156 — user tapped 「調整提醒」 → Profile 通知 prefs.
    case pushPostAllowConfirmOpenPrefs = "push_post_allow_confirm_open_prefs"
    /// NS-156 — user tapped 「先不要」 (morning guidance category off; OS permission stays).
    case pushPostAllowConfirmDisableGuidance = "push_post_allow_confirm_disable_guidance"
    /// NS-157 — lock-screen tone lint rejected the candidate 「今日一句」.
    case pushToneLintFail = "push_tone_lint_fail"
    /// NS-157 — one constrained agency rewrite accepted.
    case pushToneLintRewrite = "push_tone_lint_rewrite"
    /// NS-157 — dated NS-61 sample fallback used (never send failing string).
    case pushToneLintFallback = "push_tone_lint_fallback"
    /// NS-157 — ops alert when fail→fallback rate exceeds threshold (correlate NS-50).
    case pushToneLintFallbackAlert = "push_tone_lint_fallback_alert"
    /// Daily 「今天我關心」 picker painted (NS-130); property `daily_focus_lens_domain`.
    case dailyFocusLensShown = "daily_focus_lens_shown"
    /// User changed the day-bound focus lens (NS-130); property `daily_focus_lens_domain`.
    case dailyFocusLensChanged = "daily_focus_lens_changed"
    /// Stories share composition rendered / handed to sheet (NS-131).
    case dailyStoriesShareRender = "daily_stories_share_render"
    /// User opted into optional weather band on Stories card (NS-131; expect rare).
    case dailyStoriesShareMeterOptIn = "daily_stories_share_meter_opt_in"
    /// Invitee land opened from deep link / QR / paste (NS-132).
    case hepanInviteeLandOpen = "hepan_invitee_land_open"
    /// Invitee personal identity wow shown (NS-132).
    case hepanInviteeWowShown = "hepan_invitee_wow_shown"
    /// Invitee accepted after informed 「接受後會怎樣」 (NS-132).
    case hepanInviteeAccept = "hepan_invitee_accept"
    /// Invitee deferred / closed without guilt (NS-132).
    case hepanInviteeDefer = "hepan_invitee_defer"
    /// 合盤 「何以如此」 sheet opened (NS-133).
    case hepanWhyOpen = "hepan_why_open"
    /// 合盤 「何以如此」 sheet dismissed / finished (NS-133).
    case hepanWhyComplete = "hepan_why_complete"
    /// 合盤 「何以如此」 showed both 八字 + 紫微 bullets (NS-133).
    case hepanWhyDualShown = "hepan_why_dual_shown"
    /// Progressive explain 「想學再說」 expand (NS-134).
    case explainExpand = "explain_expand"
    /// Progressive explain time-on-card seconds (NS-134).
    case explainTimeOnCard = "explain_time_on_card"
    /// Return to Explore within 24h after expand (NS-134).
    case explainReturnExplore24h = "explain_return_explore_24h"
    /// 「溫故」 chip/card surfaced on Daily (NS-135; distinct from NS-64 / NS-121).
    case wenguShown = "wengu_shown"
    /// 「溫故」 finite sheet opened (NS-135).
    case wenguOpen = "wengu_open"
    /// 「溫故」 return-to-Daily CTA (NS-135).
    case wenguReturnDaily = "wengu_return_daily"
    /// Optional 「昨夜所念」 seed parked for tomorrow (NS-140); length bucket only.
    case morningSeedSet = "morning_seed_set"
    /// Morning seed painted once on unread Daily first-open (NS-140).
    case morningSeedShown = "morning_seed_shown"
    /// User tapped to dismiss morning seed (NS-140).
    case morningSeedDismissed = "morning_seed_dismissed"
    /// Pending seed cleared from Settings → 晨間儀式 (NS-140).
    case morningSeedCleared = "morning_seed_cleared"
    /// Morning 「醒神漸顯」 Stage A first paint (NS-141).
    case morningStagedOpen = "morning_staged_open"
    /// User tapped 「展開今日」 to enter Stage B (NS-141).
    case morningStageBExpand = "morning_stage_b_expand"
    /// User scrolled ~50% past Stage A into Stage B (NS-141).
    case morningStageBScroll = "morning_stage_b_scroll"
    /// Stage A 「今天先到這」 early close (NS-154); duration_sec logged.
    case morningEarlyClose = "morning_early_close"
    /// Expanded depth after early close same day (NS-154).
    case morningEarlyCloseThenExpand = "morning_early_close_then_expand"
    /// Same-morning mid-ritual Stage B resume (NS-155).
    case morningMidResume = "morning_mid_resume"
    /// 「接著剛才」 chip dismissed — tap or auto-fade (NS-155).
    case morningMidResumeDismiss = "morning_mid_resume_dismiss"
    /// Daily 「難日天氣」 hard-day composition shown (NS-144).
    case dailyHardDayShown = "daily_hard_day_shown"
    /// User tapped the hard-day 「可選」 gentle move (NS-144).
    case dailyHardDayOptionalMoveTapped = "daily_hard_day_optional_move_tapped"
    /// User privately kept 「今日一句」 (NS-145).
    case dailyLineBookmarkSet = "daily_line_bookmark_set"
    /// User cleared the private daily-line bookmark (NS-145).
    case dailyLineBookmarkCleared = "daily_line_bookmark_cleared"
    /// Kept line painted once on same-day calm glance (NS-145).
    case dailyLineBookmarkReshown = "daily_line_bookmark_reshown"
    /// User set soft 「今日落實」 from one 「可選」 (NS-158).
    case dailyCarrySet = "daily_carry_set"
    /// User cleared soft day-carry with 「先不帶」 (NS-158).
    case dailyCarryCleared = "daily_carry_cleared"
    /// Soft day-carry painted once on same-day glance / mid-day (NS-158).
    case dailyCarryGlanceShown = "daily_carry_glance_shown"
    /// Quiet user crossed a new 節氣 — invite eligible (NS-152).
    case jieqiReinviteEligible = "jieqi_reinvite_eligible"
    /// In-app 「節氣新氣」 banner/sheet shown (NS-152).
    case jieqiReinviteShown = "jieqi_reinvite_shown"
    /// Passive 節氣 re-invite push scheduled/sent (NS-152).
    case jieqiReinvitePushSent = "jieqi_reinvite_push_sent"
    /// User opened Daily from 節氣 invite (sheet or push) (NS-152).
    case jieqiReinviteOpened = "jieqi_reinvite_opened"
    /// User dismissed 「節氣新氣」 invite (NS-152).
    case jieqiReinviteDismissed = "jieqi_reinvite_dismissed"
    /// Consecutive ignored reactivation touches toward quiet (NS-153).
    case reactivationIgnoreCount = "reactivation_ignore_count"
    /// Entered reactivation quiet after M ignored touches (NS-153).
    case reactivationQuietEntered = "reactivation_quiet_entered"
    /// Exited reactivation quiet on meaningful return (NS-153).
    case reactivationQuietExited = "reactivation_quiet_exited"

    /// Stable ordered list matching the NS-50 acceptance criterion.
    ///
    /// Retention companions (e.g. `morning_ritual_tap`) live on `AnalyticsEvent`
    /// but stay outside this core funnel list.
    static let coreFunnel: [AnalyticsEvent] = [
        .signup,
        .birthSubmit,
        .chartViewBazi,
        .chartViewZiwei,
        .dailyOpen,
        .pushOptIn,
        .friendAdd,
        .paywallView,
    ]

    /// Human-readable Traditional Chinese label for debug / QA.
    var titleZh: String {
        switch self {
        case .signup: return "註冊／登入"
        case .birthSubmit: return "送出出生資料"
        case .chartViewBazi: return "查看八字盤"
        case .chartViewZiwei: return "查看紫微盤"
        case .dailyOpen: return "開啟每日"
        case .pushOptIn: return "開啟推播"
        case .friendAdd: return "新增好友"
        case .paywallView: return "看到付費牆"
        case .morningRitualTap: return "點擊晨間指引"
        case .pushMute24h: return "靜音推播二十四小時"
        case .pushOptOut: return "關閉推播"
        case .widgetTap: return "點擊桌面小工具"
        case .dailyLessonOpen: return "開啟今日一識"
        case .dailyLessonComplete: return "完成今日一識"
        case .welcomeBackShown: return "顯示歡迎回來"
        case .welcomeBackContinue: return "繼續今日指引"
        case .eveningWindDownShown: return "顯示晚間收心"
        case .eveningJournalSaved: return "保存晚間筆記"
        case .hepanPromptView: return "查看合盤話題"
        case .hepanPromptShare: return "分享合盤話題"
        case .exploreLessonOpen: return "開啟探索小課"
        case .exploreLessonComplete: return "完成探索小課"
        case .exploreLessonToChart: return "從探索回到命盤"
        case .chartToExplore: return "從命盤了解概念"
        case .exploreToChart: return "回到我的盤"
        case .dualExplainToggle: return "切換雙盤解說"
        case .pauseStarted: return "開始暫停指引"
        case .pauseEnded: return "結束暫停指引"
        case .pauseEarlyResume: return "提早恢復指引"
        case .pauseResumeShown: return "顯示暫停結束歡迎"
        case .pauseResumeContinue: return "繼續今日暫停結束指引"
        case .pauseResumeDismiss: return "關閉暫停結束歡迎"
        case .longGapReentryShown: return "顯示長間隔回歸"
        case .longGapReentryContinue: return "繼續今日長間隔指引"
        case .midQuietReentryShown: return "顯示中安靜回歸"
        case .midQuietReentryContinue: return "繼續今日中安靜指引"
        case .midQuietReentryDismiss: return "關閉中安靜回歸"
        case .coldOpenLandedDaily: return "早晨開啟落在每日"
        case .morningRitualComplete: return "完成今日已讀"
        case .softAskShown: return "顯示推播軟詢問"
        case .softAskAccepted: return "接受推播軟詢問"
        case .softAskDeferred: return "稍後推播軟詢問"
        case .osPermissionGranted: return "系統通知已允許"
        case .osPermissionDenied: return "系統通知已拒絕"
        case .settingsRecoveryOpened: return "開啟通知設定復原"
        case .pushSendTimeSet: return "設定晨間提醒時間"
        case .pushScheduledAt: return "已排程晨間提醒"
        case .dailyScoreTap: return "點擊今日氣象"
        case .dailyScoreFocusView: return "查看焦點氣象"
        case .dailyAgencyTap: return "點擊今日可選"
        case .hepanInviteSent: return "發送合盤邀請"
        case .hepanInviteAccepted: return "接受合盤邀請"
        case .hepanInviteExpired: return "合盤邀請過期"
        case .hepanRevokeOpened: return "開啟解除合盤"
        case .hepanRevokeConfirmed: return "確認解除合盤"
        case .hepanFrictionShown: return "顯示難處天氣"
        case .hepanFrictionOptionalMoveTapped: return "點擊難處可選"
        case .hepanLensView: return "查看合盤鏡頭"
        case .hepanLensSwitch: return "切換合盤鏡頭"
        case .onboardingWowShown: return "顯示首次雙盤高潮"
        case .onboardingToDailyTap: return "從高潮前往今日指引"
        case .onboardingWowSkippedSecondary: return "稍後再說略過高潮"
        case .onboardingFriendsSkipped: return "略過邀請好友"
        case .onboardingFriendsStarted: return "開始邀請好友"
        case .onboardingOsPermissionBlocked: return "導覽阻擋系統通知詢問"
        case .exploreFirstOpen: return "首次開啟探索"
        case .exploreLandingCta: return "探索落地頁開始學習"
        case .exploreLandingDismiss: return "稍後再說探索落地頁"
        case .dailyTermChipTap: return "點擊每日術語芯片"
        case .dailyTermSheetDismiss: return "關閉每日術語說明"
        case .dailyTermToExplore: return "從術語說明前往探索"
        case .widgetEduShown: return "顯示小組件安裝引導"
        case .widgetEduDismiss: return "稍後小組件安裝引導"
        case .widgetEduDone: return "完成小組件安裝引導"
        case .widgetInstalled: return "已安裝小組件"
        case .eveningSoftEnableShown: return "顯示晚間收心軟開啟"
        case .eveningSoftEnableAccept: return "接受晚間收心軟開啟"
        case .eveningSoftEnableDecline: return "婉拒晚間收心軟開啟"
        case .eveningColdOpen: return "晚間開啟落在每日"
        case .eveningComplete: return "今晚已收"
        case .eveningSnooze: return "晚間提醒稍後"
        case .eveningSkip: return "今晚略過"
        case .eveningReopenGlance: return "同夜再開今晚已收"
        case .morningMicroIntentShown: return "顯示今日可做微意圖"
        case .morningMicroIntentChosen: return "選擇今日可做微意圖"
        case .morningMicroIntentSkipped: return "略過今日可做微意圖"
        case .sameDayReopenGlance: return "同日再開已收到一瞥"
        case .dailyFirstViewportImpression: return "每日首屏一句印象"
        case .dualPeekTap: return "點擊八字紫微雙句"
        case .timeToFirstGuidanceMs: return "首句指引就緒毫秒"
        case .pushMorningSuppressedAlreadyDone: return "晨間推播因已讀略過"
        case .pushMorningSuppressedForeground: return "前景略過晨間推播"
        case .pushMorningSent: return "晨間推播已送出"
        case .pushSnoozeTapped: return "稍後再看"
        case .pushSnoozeDelivered: return "稍後提醒已送達"
        case .pushInterruptionLevelAlert: return "推播緊急等級告警"
        case .pushTapped: return "點擊推播"
        case .dailyProvenanceOpen: return "開啟何以如此"
        case .dailyProvenanceBaziView: return "查看八字依據"
        case .dailyProvenanceZiweiView: return "查看紫微依據"
        case .dailySoftShareTap: return "分享今日一句"
        case .dailySoftShareCopy: return "複製今日一句"
        case .dailySoftShareComplete: return "完成分享今日一句"
        case .hepanSoftInviteShown: return "顯示合盤軟邀請"
        case .hepanSoftInviteAccept: return "接受合盤軟邀請"
        case .hepanSoftInviteDismiss: return "稍後合盤軟邀請"
        case .hepanScoreView: return "查看合盤節奏"
        case .hepanScoreDetailExpand: return "展開合盤節奏細節"
        case .exploreResumeShown: return "顯示探索接著上次"
        case .exploreResumeTap: return "點擊探索接著上次"
        case .exploreRestartTap: return "點擊探索從頭再看"
        case .exploreLocateShown: return "顯示探索找盤練習"
        case .exploreLocateSuccess: return "完成探索找盤練習"
        case .exploreLocateSkip: return "略過探索找盤練習"
        case .exploreLocateDualPeek: return "探索找盤另一盤一瞥"
        case .onboardingTimePrecisionUnknown: return "導覽選擇時辰不詳"
        case .onboardingUnknownToDaily: return "不詳時辰前往今日指引"
        case .onboardingDingpanInviteTap: return "點擊稍後定盤確認"
        case .authSoftAskShown: return "顯示登入軟詢問"
        case .authSoftAskAccepted: return "接受登入軟詢問"
        case .authSoftAskDeferred: return "稍後登入軟詢問"
        case .widgetFreshnessOk: return "小組件今日內容就緒"
        case .widgetStaleWaiting: return "小組件等待今日內容"
        case .widgetDeeplinkMiss: return "小組件深連結未達每日"
        case .widgetGlanceModeSet: return "設定小組件樣式"
        case .widgetFaceRendered: return "渲染小組件樣式"
        case .widgetMarkReceived: return "小組件標為今日已收"
        case .widgetMarkReceivedAlreadyDone: return "小組件已收再點"
        case .dailyDayRollover: return "每日日界刷新"
        case .pushIgnoreStreak: return "晨間忽略連續次數"
        case .pushCooldownEntered: return "進入晨間提醒休息"
        case .pushCooldownExited: return "結束晨間提醒休息"
        case .pushCategoryToggled: return "切換推播類別"
        case .dailyPaywallBlockedMidRitual: return "阻擋晨間儀式中付費牆"
        case .dailySoftUpsellAfterComplete: return "今日已讀後軟升級"
        case .dailySoftUpsellDismiss: return "關閉今日軟升級"
        case .dailyDivergenceShown: return "顯示兩種天氣"
        case .dailyDivergenceBaziFocus: return "聚焦八字天氣"
        case .dailyDivergenceZiweiFocus: return "聚焦紫微天氣"
        case .dailyDivergenceChartHandoff: return "從兩種天氣前往命盤"
        case .hepanTodayView: return "查看今日相處"
        case .hepanTodayComplete: return "收起今日相處"
        case .hepanTodayListHighlightDismiss: return "略過今日可看"
        case .hepanVisibilityDefaultView: return "查看合盤摘要可見範圍"
        case .hepanVisibilityOptInPending: return "等待互相可見命盤"
        case .hepanVisibilityMutualEnabled: return "啟用互相可見命盤"
        case .hepanVisibilityRevoked: return "改回合盤摘要"
        case .chartQAShown: return "顯示問問你的盤"
        case .chartQAAsk: return "送出問問你的盤"
        case .chartQAAnswer: return "收到問問你的盤回答"
        case .chartQADone: return "結束問問你的盤"
        case .chartQAQuota: return "問問你的盤次數用完"
        case .exploreCuriosityShown: return "顯示下一個好奇"
        case .exploreCuriosityBookmark: return "記下明天好奇"
        case .exploreCuriosityDismiss: return "略過下一個好奇"
        case .exploreBridgeOpen: return "開啟同一件事橋接"
        case .exploreBridgeComplete: return "完成雙說法面板"
        case .exploreBridgeChartToggle: return "從橋接切換命盤"
        case .exploreBridgeNudgeShown: return "顯示橋接下一個好奇"
        case .exploreBridgeDailyReturn: return "從橋接回每日"
        case .explorePageClose: return "這一頁夠了"
        case .explorePageNudgeAccept: return "接下一個好奇"
        case .onboardingDraftSaved: return "保存導覽草稿"
        case .onboardingResumeShown: return "顯示接著排盤"
        case .onboardingResumeContinued: return "繼續接著排盤"
        case .onboardingResumeRestarted: return "重新開始排盤"
        case .onboardingGenderShown: return "顯示排盤用性別"
        case .onboardingGenderSelected: return "選擇排盤用性別"
        case .onboardingCityShown: return "顯示為何要出生地"
        case .onboardingCitySelected: return "選擇出生城市"
        case .onboardingCitySkipped: return "略過出生地"
        case .onboardingCityGPSTapped: return "點擊目前位置填入"
        case .onboardingCalendarSystemSelected: return "選擇曆法"
        case .onboardingLeapMonthUsed: return "選用閏月"
        case .onboardingLichunNoteExpanded: return "展開立春說明"
        case .onboardingCityGPSDenied: return "拒絕目前位置填入"
        case .onboardingDualLensShown: return "顯示兩種視角"
        case .onboardingDualLensPeekBazi: return "先看八字視角"
        case .onboardingDualLensPeekZwds: return "先看紫微視角"
        case .onboardingDualLensContinued: return "從雙視角繼續今日指引"
        case .onboardingChartBuildingShown: return "顯示排盤中"
        case .onboardingChartBuildingReadyMs: return "排盤完成耗時"
        case .onboardingChartBuildingFailed: return "排盤失敗"
        case .morningCueSet: return "設定晨間接續提示"
        case .morningCueCleared: return "清除晨間接續提示"
        case .morningCueHomeTap: return "點擊晨間接續首頁"
        case .morningConsecutiveBridgeShown: return "顯示連續日晨間橋接"
        case .pushTZUpdated: return "更新推播時區"
        case .pushDeferredQuietHours: return "安靜時段延後推播"
        case .pushRitualDayKey: return "記錄儀式日鍵"
        case .pushAuthStatus: return "推播授權狀態"
        case .pushProvisionalGranted: return "取得通知中心試用"
        case .pushUpgradeSoftAskShown: return "顯示鎖屏升級軟詢問"
        case .pushUpgradeSoftAskAccepted: return "接受鎖屏升級"
        case .pushUpgradeSoftAskDeclined: return "稍後鎖屏升級"
        case .pushPostAllowConfirmShown: return "顯示就這樣提醒你"
        case .pushPostAllowConfirmDismissed: return "關閉就這樣提醒你"
        case .pushPostAllowConfirmOpenPrefs: return "從就這樣提醒你開通知設定"
        case .pushPostAllowConfirmDisableGuidance: return "先不要晨間指引"
        case .pushToneLintFail: return "語氣守門未過"
        case .pushToneLintRewrite: return "語氣守門改寫"
        case .pushToneLintFallback: return "語氣守門後備句"
        case .pushToneLintFallbackAlert: return "語氣守門後備偏高"
        case .dailyFocusLensShown: return "顯示今天我關心"
        case .dailyFocusLensChanged: return "切換今天我關心"
        case .dailyStoriesShareRender: return "產生限時動態分享卡"
        case .dailyStoriesShareMeterOptIn: return "附上今日氣象分享"
        case .hepanInviteeLandOpen: return "開啟合盤邀請落地"
        case .hepanInviteeWowShown: return "顯示邀請身份 wow"
        case .hepanInviteeAccept: return "接受合盤邀請落地"
        case .hepanInviteeDefer: return "稍後合盤邀請落地"
        case .hepanWhyOpen: return "開啟合盤何以如此"
        case .hepanWhyComplete: return "完成合盤何以如此"
        case .hepanWhyDualShown: return "顯示合盤雙盤依據"
        case .explainExpand: return "展開白話術語說明"
        case .explainTimeOnCard: return "白話說明停留時長"
        case .explainReturnExplore24h: return "二十四小時內回到探索"
        case .wenguShown: return "顯示溫故"
        case .wenguOpen: return "開啟溫故"
        case .wenguReturnDaily: return "溫故回到今日"
        case .morningSeedSet: return "設定昨夜所念"
        case .morningSeedShown: return "顯示昨夜所念"
        case .morningSeedDismissed: return "關閉昨夜所念"
        case .morningSeedCleared: return "清除昨夜所念"
        case .morningStagedOpen: return "醒神漸顯開場"
        case .morningStageBExpand: return "展開今日（點擊）"
        case .morningStageBScroll: return "展開今日（捲動）"
        case .morningEarlyClose: return "今天先到這"
        case .morningEarlyCloseThenExpand: return "先到這後展開"
        case .morningMidResume: return "接著剛才"
        case .morningMidResumeDismiss: return "關閉接著剛才"
        case .dailyHardDayShown: return "顯示難日天氣"
        case .dailyHardDayOptionalMoveTapped: return "點擊難日可選"
        case .dailyLineBookmarkSet: return "留下今日一句"
        case .dailyLineBookmarkCleared: return "清除留下的一句"
        case .dailyLineBookmarkReshown: return "再看留下的一句"
        case .dailyCarrySet: return "設定今日落實"
        case .dailyCarryCleared: return "清除今日落實"
        case .dailyCarryGlanceShown: return "顯示今日落實一瞥"
        case .jieqiReinviteEligible: return "節氣新氣符合邀請"
        case .jieqiReinviteShown: return "顯示節氣新氣"
        case .jieqiReinvitePushSent: return "發送節氣新氣推播"
        case .jieqiReinviteOpened: return "開啟節氣新氣"
        case .jieqiReinviteDismissed: return "關閉節氣新氣"
        case .reactivationIgnoreCount: return "再啟忽略次數"
        case .reactivationQuietEntered: return "進入再啟安靜"
        case .reactivationQuietExited: return "結束再啟安靜"
        }
    }
}
