## NS-142: Push — interruption level Passive default · never Time Sensitive / Critical for Daily
- Completed: 2026-12-17
- Branch: feat/NS-142 → merged to main
- PR: https://github.com/Charleschtsoi/North-Star/pull/144
- Files: backend/app/services/push_interruption.py; apns.py; push_dispatch.py; test_push_interruption_ns142.py; ios PushInterruptionPolicy.swift; DailyReminderScheduler.swift; ProfileView.swift; AnalyticsEvent/Service; entitlements; PushInterruptionPolicyTests.swift; stories sync/backlog
- Notes: Guidance morning/evening always Passive interruption; APNs + local UN content aligned; Settings 「不會用緊急通知打斷你」; analytics push_interruption_level + alert; no TS/Critical entitlements; regress NS-101/61/128. Linux 10/10 + related 54 green.

## NS-124: Retention — post-Pause 「暫停結束」 agency-affirming resume

## NS-129: Push — provisional quiet trial → soft-ask upgrade (opt-in without cold OS burn)
- Completed: 2026-12-04
- Branch: feat/NS-129 → merged to main
- PR: https://github.com/Charleschtsoi/North-Star/pull/131
- Files: NotificationPermissionGateway.swift; NotificationPermissionCoordinator.swift; NotificationSoftAskSheet.swift; DailyHomeView.swift; DailyReminderScheduler.swift; ProfileView.swift; AnalyticsEvent/Service; NotificationProvisionalTests.swift; NotificationSoftAskTests.swift; AnalyticsTests.swift; test_push_provisional_ns129.py; stories sync/backlog
- Notes: After first Daily value, request provisional once (no interruptive dialog); morning 「今日一句」 only while provisional (no evening/badge FOMO); soft-ask upgrade CTA 「改為在鎖屏輕輕提醒」; Turn Off → Settings only; Profile status 通知中心試用中 / 鎖屏提醒已開 / 已關閉; analytics push_auth_status / push_provisional_granted / push_upgrade_soft_ask_*. Linux smoke 14+9 green.
- Completed: 2026-11-29
- Branch: feat/NS-124 → merged to main
- PR: https://github.com/Charleschtsoi/North-Star/pull/126
- Files: PauseResume.swift, PauseResumeSheet.swift, ReentryPolicy.swift, GuidancePause.swift, RootView.swift, AnalyticsEvent/Service, PauseResumeTests, test_pause_resume_ns124.py (+ NS-71 routing updates)
- Notes: One-shot 「暫停結束 · 歡迎回來」 after Pause ends; supersedes NS-65/71 for that open; widget republish to normal today face; analytics pause_resume_shown/continue/dismiss. Linux smoke 7 NS-124 (+ NS-65/71 → 21) green.

## NS-116: Daily — free morning ritual never mid-interrupted by paywall
- Completed: 2026-11-21
- Branch: feat/NS-116 → merged to main (PR #118)
- Files: DailyRitualPaywallPolicy.swift; DailyRitualSoftUpsellBanner.swift; DailyHomeView.swift; DailyWeatherScoreStrip.swift; AnalyticsEvent/Service; DailyRitualPaywallTests.swift; AnalyticsTests.swift; test_daily_ritual_paywall_ns116.py; stories sync/backlog
- Notes: Policy blocks cold-open / mid-scroll / timed SoftPaywall; optional dismissible soft-upsell after 「今日已讀」; Premium-labeled depth taps may open SoftPaywall; analytics daily_paywall_blocked_mid_ritual / daily_soft_upsell_after_complete / daily_soft_upsell_dismiss. Linux smoke **9** green (+ NS-88/89/102/109/112 still green). Notion NS-116 → Done. Next = NS-117.

## NS-113: Morning — in-app day-bound Daily freshness (midnight / foreground rollover)
- Completed: 2026-11-18
- Branch: feat/NS-113 → merged to main (PR #115)
- Files: LocalCalendarDay.swift; NorthStarApp.swift; RootView.swift; DailyHomeView.swift; AnalyticsEvent/Service; LocalCalendarDayTests.swift; AnalyticsTests.swift; test_daily_day_freshness_ns113.py; stories sync/backlog
- Notes: LocalCalendarDayStore shares NS-110 day key; rebind on scenePhase.active / NSCalendarDayChanged / significantTimeChange; new day resets unread ritual UI; calm skeleton while awaiting; analytics daily_day_rollover (foreground|calendar_day_changed|cold_open). Linux smoke **8** green (+ NS-112/110 still green). Notion NS-113 → Done. Next = NS-114.

## NS-112: Morning — 「今日可做」 one-breath micro-intent before 「今日已讀」
- Completed: 2026-11-17
- Branch: feat/NS-112 → merged to main (PR #114)
- Files: MorningMicroIntent.swift, MorningMicroIntentView.swift, MorningLeadView.swift, DailyHomeView.swift, SameDayReopenGlanceView.swift, AnalyticsEvent/Service, MorningMicroIntentTests.swift, test_morning_micro_intent_ns112.py; sync backlog NS-268/269
- Notes: Optional one 「今日可做」 from NS-89 「可選」 before 「今日已讀」; 「略過」 / mark-done without select = skip; same-day glance may show chosen line; analytics morning_micro_intent_shown|chosen|skipped. Linux smoke **6** green (+ NS-111 still green). Notion NS-112 → Done. Next = NS-113.

## NS-108: Onboarding — 「時辰不確定」 honesty path (no silent fake precision)
- Completed: 2026-11-13T16:09:43Z
- Branch: feat/NS-108 → merged to main
- Files: BirthTimeHonesty.swift; BirthTimeConfidenceBanner.swift; OnboardingView; OnboardingClimax(+View); DualChartRevealModel/View; DualIdentitySummary; Shichen; DailyHomeView; ChartHomeView; AnalyticsEvent/Service; BirthTimeHonestyTests; test_birth_time_honesty_ns108.py; stories sync/backlog
- Notes: Three-way 確切/時辰/不詳; unknown skips 定盤, suppresses confident 命宮, honesty chip + soft Profile refine; Daily/Chart confidence banners; analytics onboarding_time_precision_*; NS-93 notDetermined intact. Synced NS-258–259. PR #110. **30** Linux smoke green (+ NS-22/92/93). Notion NS-108 → Done. Next = NS-109.

## NS-102: Daily — 「何以如此」 dual provenance (八字×紫微 grounding)
- Completed: 2026-11-07T16:06:27Z
- Branch: feat/NS-102 → merged to main
- Files: DailyProvenance.swift; DailyProvenanceView.swift; DailyHomeView; AnalyticsEvent/Service; DailyProvenanceTests.swift; test_daily_provenance_ns102.py; stories sync/backlog
- Notes: Collapsed 「何以如此」 below NS-99 skim; ≤2 plain-language lines from 日主×流日 + 紫微 palace cue; free-tier readable; analytics daily_provenance_*. Synced NS-246–247. PR #103. **7** Linux smoke green (+ NS-99 still green). Notion NS-102 → Done. Next = NS-103.

## NS-101: Push — 「今日一句」 payload contract (no upsell / no FOMO teaser)
- Completed: 2026-11-06T16:13:58Z
- Branch: feat/NS-101 → merged to main
- Files: push_payload.py; push_copy/dispatch; PushPayloadBuilder.swift; DailyGuidanceLibrary; DailyReminderScheduler; NorthStarApp tap→Daily; AnalyticsEvent/Service; approved_daily_lines +10; test_push_payload_ns101.py; PushPayloadTests.swift; stories sync/backlog
- Notes: Body = NS-99 lead (≤50 truncate); hard bans for paywall/unlock/streak/大凶; remote+local share contract; analytics push_tapped → daily_open payload_source=jin_yi_ju. Synced NS-244–245. PR #102. **20** NS-101 Linux smoke green (+ NS-34/61/100 still green). Notion NS-101 → Done. Next = NS-102.

## NS-89: Daily — 宜忌 as 「可選 / 緩一緩」 agency options

## NS-100: Push — suppress morning nudge when Daily already done
- Completed: 2026-11-05T16:08:24Z
- Branch: feat/NS-100 → merged to main
- Files: MorningPushSuppression.swift; DailyReminderScheduler; NorthStarApp willPresent; PushNotificationService + APIClient ritual-done; DailyHomeView wire; AnalyticsEvent/Service; push_cadence/dispatch/api/schemas; test_morning_push_suppress_ns100.py; MorningPushSuppressionTests.swift; stories sync/backlog
- Notes: Ritual-done = daily_open OR 「今日已讀」. Cancel today's local morning only; POST /push/ritual-done for send-time skip; foreground banner suppress; evening independent; analytics push_morning_suppressed_already_done / foreground / sent. Synced NS-242–243. PR #101. **14** Linux smoke green (+ NS-34/61/70/87 still green). Notion NS-100 → Done. Next = NS-101.

## NS-92: Onboarding — first wow → 今日指引 handoff
- Completed: 2026-10-28T16:09:54Z
- Branch: feat/NS-92 → merged to main (PR #93)
- Files: OnboardingClimax.swift, OnboardingClimaxView.swift, OnboardingView.swift, DualChartRevealView.swift, AnalyticsEvent/Service, OnboardingClimaxTests.swift, AnalyticsTests.swift, NotificationSoftAskTests.swift, backend/tests/test_onboarding_climax_ns92.py (+ NS-24/NS-86 companion updates), stories/*
- Notes: Post-reveal climax → 「看今日指引」 lands free 每日 (`onboarding_wow`); quieter 「稍後再說」; no OS dialog/paywall/forced friends; agency copy bans; analytics outside coreFunnel. Soft-paired NS-93 (removed circular hard dep). Synced NS-226–229. **6** NS-92 + **19** companion tests green.

- Completed: 2026-10-25T16:05:50Z
- Branch: feat/NS-89 → merged to main (PR #90)
- Files: DailyAgencyOption.swift, DailyAgencyOptionsView.swift, DailyHomeView.swift, WidgetDailyPublisher.swift, DailyGuidanceWidget.swift, AnalyticsEvent/Service, DailyAgencyOptionTests.swift, WidgetDailyTests.swift, backend/tests/test_daily_agency_options_ns89.py, stories/*
- Notes: Daily 宜/忌 → 「今日可選 / 今日緩一緩」; max 2/column; NS-73 why-sheet; ban list; free both columns; no failed UI; unified list; analytics `daily_agency_tap`. Synced NS-220–221. Notion NS-89 → Done. **10** NS-89 tests green (`tests/test_daily_agency_options_ns89.py`).

## NS-86: Push — soft-ask after first 每日 value (opt-in quality)
- Completed: 2026-10-22T16:25:00Z
- Branch: feat/NS-86 → merged to main (PR #87)
- Files: NotificationPermissionCoordinator.swift, NotificationSoftAskSheet.swift, DailyHomeView.swift, OnboardingView.swift, ProfileView.swift, AnalyticsEvent/Service, NotificationSoftAskTests.swift, backend/tests/test_push_soft_ask_ns86.py, stories/*
- Notes: Post-value soft-ask (≤2 shows, ≥3-day spacing); Allow → OS dialog; Later leaves notDetermined; onboarding no longer burns dialog; Profile Settings recovery when denied; analytics soft_ask_* + os_permission_* + settings_recovery_opened. Synced NS-214–217. Notion NS-86 → Done. **9** NS-86 tests green (`tests/test_push_soft_ask_ns86.py`).

## NS-77: Morning — cold-open daypart lands on 每日
- Completed: 2026-10-19T16:07:48Z
- Branch: feat/NS-77 → merged to main (PR #84)
- Files: ios/NorthStar/Models/ColdOpenDaypartPolicy.swift, AppNavigationStore.swift, RootView.swift, NorthStarApp.swift, ProfileView.swift, AnalyticsEvent/Service, ColdOpenDaypartTests.swift, backend/tests/test_cold_open_daypart_ns77.py, stories/*
- Notes: Morning (05–11) cold/warm icon opens land on 每日 when 「早晨開啟時先看每日」 is ON (default). Deep links/widgets/notifications suppress daypart land. Analytics `cold_open_landed_daily` with daypart + via_notification=false. Synced NS-208/209. Notion NS-77 → Done. **8** NS-77 tests green (`tests/test_cold_open_daypart_ns77.py`).

## NS-65: Re-engagement — kind welcome-back (no shame streaks)
- Completed: 2026-10-12
- Branch: feat/NS-65 → merged to main (PR #77)
- Files: ios/NorthStar/Models/WelcomeBackModel.swift, ios/NorthStar/Views/WelcomeBackSheet.swift, ios/NorthStar/Views/RootView.swift, ios/NorthStar/Views/DailyHomeView.swift, ios/NorthStar/Analytics/AnalyticsEvent.swift, ios/NorthStar/Analytics/AnalyticsService.swift, ios/NorthStarTests/WelcomeBackTests.swift, ios/NorthStarTests/AnalyticsTests.swift, backend/tests/test_welcome_back_ns65.py, stories/backlog.json, stories/sync.md
- Notes: Quiet-period welcome-back sheet (≥2 local days without daily_open); today summary + ≤3 calm highlights; CTA → Daily; no red broken-streak UI; analytics welcome_back_shown / welcome_back_continue. Synced NS-194/195. Notion NS-65 → Done. **7** NS-65 tests green (`tests/test_welcome_back_ns65.py`).

## NS-64: Daily — 今日一識 micro-lesson curiosity loop
- Completed: 2026-10-11T16:09:26Z
- Branch: feat/NS-64 → merged to main (PR #76)
- Files: `DailyLesson.swift`, `DailyLessonCard.swift`, DailyHomeView, AnalyticsEvent/Service, XCTest + Linux smoke tests
- Notes: Finite Daily 「今日一識」 card keyed to 流日干支 / 流日星; ≤120 繁中 + EN; 「讀完了」 primary + 「學多一點」→Explore; `daily_lesson_open` / `daily_lesson_complete`. Synced NS-192–193. Notion NS-64 → Done. **7** NS-64 tests green (`tests/test_daily_lesson_ns64.py`).

## NS-63: Identity greeting — 日主·命宮 personal welcome
- Completed: 2026-10-10T16:07:47Z
- Branch: feat/NS-63 → merged to main (PR #75)
- Files: `IdentityGreeting.swift`, `IdentityGreetingView.swift`, ChartHomeView / DailyHomeView / ProfileView, XCTest + Linux smoke tests
- Notes: Daypart greeting 「早安/午安/晚安，{日主} · {命宮主星}」 reusable on Home/Daily/Profile; 八字-only / 紫微-only fallbacks; one-shot ink-fade; 繁中/EN localization keys. Synced NS-190–191. Notion NS-63 → Done. **7** NS-63 tests green (`tests/test_identity_greeting_ns63.py`).

## NS-61: Push — ethical cadence & quiet hours (positive habit)
- Completed: 2026-10-08T16:15:00Z
- Branch: feat/NS-61 → merged to main (PR #73)
- Files: `push_cadence.py`, `push_dispatch.py`, `push_copy.py`, `safety.py`, `approved_daily_lines.json`, push API/schemas/tasks, `PushCadenceSettings.swift`, PushNotificationService / DailyReminderScheduler / ProfileView / analytics, XCTest + Linux smoke tests
- Notes: Default 1 morning push/day; evening wind-down opt-in (cap 2); quiet hours 22:00–07:00; mute 24h/7d actions; FOMO/fatalism copy bans; 20 approved QA lines; analytics `push_mute_24h` / `push_opt_out`. Synced NS-186–187. Notion NS-61 → Done. **19** NS-61 tests green (`tests/test_push_cadence_ns61.py`).

# Completed stories

## NS-58: Implement ZWDS LLM Domain Strategy Agent
- Completed: 2026-10-05
- Branch: feat/NS-58 → merged to main (PR #70)
- Files: backend/app/ai/ziwei_domain_strategist.py, backend/app/tests/test_ziwei_strategy.py, stories/backlog.json, stories/sync.md, stories/ideas.md
- Notes: `defensive_domain_strategist` translates chart_json.ziwei alerts (Jordan Career/地劫) into SwiftUI palace/severity/actions[]; prompt forbids star recompute; NS-40 safety. 18 NS-58 tests green. Synced NS-180–181. Notion NS-58 → Done. API route deferred to ideas.md.


## NS-56: Build ZWDS Lunar Matrix & Anchor Palaces
- Completed: 2026-10-03
- Branch: feat/NS-56 → merged to main (PR #68)
- Files: backend/engine/ziwei/palaces.py, backend/engine/tests/test_ziwei_palaces.py, stories/sync.md, stories/backlog.json
- Notes: TST→solar_to_lunar(閏月-safe)→命宮/十二宮; Palace enum + Jordan domain keys; charts.ming_gong_position helpers; Jordan 巳命 golden. engine **716** green. Synced NS-176–177. Notion NS-56 → Done.

## NS-55: Implement Bazi LLM Interpretation Agent (Load Balancer)
- Completed: 2026-10-02
- Branch: feat/NS-55 → merged to main (PR #67)
- Files: backend/app/ai/bazi_load_balancer.py, backend/app/tests/test_bazi_interpret.py, stories/sync.md
- Notes: Elemental load-balancer agent translates `chart_json.bazi` Heavy/Needs flags into SwiftUI `title`/`levers[]`/`disclaimers`; system prompt forbids 干支/五行 recalculation; Alex Fire/Water fixture; NS-40 safety moderation. 13 NS-55 tests green. Notion NS-55 → Done.

## NS-54: Develop Bazi Elemental Matrix Engine (typed JSON)
- Completed: 2026-10-01
- Branch: feat/NS-54 → merged to main (PR #66)
- Files: backend/engine/bazi/matrix.py, backend/app/models/schemas/bazi.py, backend/app/models/schemas/__init__.py, backend/engine/tests/test_bazi_matrix.py
- Notes: TST→節氣→四柱→五行 matrix; product mock `day_master`/`five_elements`/`imbalance` (Heavy/Needs); `to_chart_json_bazi` for charts.chart_json.bazi; 35 NS-54 tests; engine suite **699** green. Synced NS-172–175. Notion NS-54 → Done.

## NS-53: Build True Solar Time (TST) Converter + /solar-convert API
- Completed: 2026-09-30
- Branch: feat/NS-53 → merged to main (PR #65)
- Files: backend/engine/calendar/true_solar.py, backend/app/api/time.py, backend/app/schemas/time.py, backend/app/api/router.py, backend/engine/tests/test_true_solar_api.py, backend/tests/test_solar_convert.py
- Notes: In-process POST /api/v1/time/solar-convert over NS-07 core; longitude + EoT; TST ISO + offset minutes + 時辰 changed; HK/SG/TW goldens (Alex −23m). engine **664** + backend/tests **450** green (27 NS-53). Notion NS-53 → Done.


## NS-52: Phase 3 stub — 易經占卜 module
- Completed: 2026-09-29
- Branch: feat/NS-52 → merged to main (PR #64)
- Files: docs/phase3/yijing-outline.md, ios/NorthStar/Views/YiJingStubView.swift, ios/NorthStar/Views/ExploreHomeView.swift, ios/NorthStarTests/YiJingStubTests.swift, backend/tests/test_yijing_stub_ns52.py
- Notes: Explore secondary Phase 3 placeholder (no live draw); hexagram draw + interpretation outline documented; MVP non-critical. backend/tests **438** green (5 NS-52). Synced NS-168–171. Notion NS-52 → Done.


## NS-49: 紫微 — 宮干四化 advanced overlay (Phase 2)
- Completed: 2026-09-28
- Branch: feat/NS-49 → merged to main (PR #63)
- Files: `backend/engine/ziwei/palace_sihua.py`, `chart.py`, `__init__.py`, `engine/tests/test_palace_sihua_ns49.py`, `app/services/entitlements.py`, `tests/test_palace_sihua_ns49.py`, `ios GongGanSiHuaEngine`, `ZiWeiPalaceGridView`, `DualChart`, `EntitlementDTOs`, `GongGanSiHuaTests.swift`
- Notes: 五虎遁 palace stems → 祿權科忌 for all 12; 自化 vs 對宮飛入; chart 「宮干」 toggle; premium `gonggan_sihua`. engine **649** + backend/tests **433** green (18 NS-49). Synced NS-164–167. Notion NS-49 → Done.

## NS-46: Shareable IG Stories cards (Phase 2)
- Completed: 2026-09-25
- Branch: feat/NS-46 → merged to main (PR #57)
- Files: `backend/app/services/share_card.py`, `share_storage.py`, `schemas/share.py`, `api/share.py`, `tests/test_share_cards_ns46.py`, `ios ShareCardDTO/ShareCardService/ActivityShareSheet`, `DailyHomeView`, `APIClient`, `ShareCardTests.swift`
- Notes: Dark 9:16 (1080×1920) share cards via Pillow → S3 share-assets (local/memory fallback); Daily 「分享到限時動態」 opens native UIActivityViewController; PII limited to chosen display name. 19 NS-46 tests; full backend/tests **392** green. Synced NS-156–159 into backlog. Notion NS-46 → Done.

## NS-45: 雙盤 cross-analysis AI reports (Phase 2)
- Completed: 2026-09-24
- Branch: feat/NS-45 → merged to main (PR #56)
- Files: `backend/app/ai/cross_analysis.py`, `templates/cross_analysis.j2`, `prompts.py`, `schemas/cross_analysis.py`, `api/cross_analysis.py`, `tests/test_cross_analysis_ns45.py`, `ios CrossAnalysisView/Store/DTO`, `ChartHomeView`, `APIClient`, `CrossAnalysisTests.swift`
- Notes: Premium `POST /ai/cross-analysis` merges 財運/事業/感情/健康; shared highlights + dual perspectives on divergence; 命盤「雙盤對讀」UI + soft paywall (`cross_analysis`). 17 NS-45 tests; full backend/tests **373** green. Notion NS-45 → Done.

## NS-44: Explore — AI conversational Q&A (Phase 2)
- Completed: 2026-09-23
- Branch: feat/NS-44 → merged to main (PR #55)
- Files: `backend/app/ai/qa.py`, `templates/qa_chat.j2`, `prompts.py`, `rag/retrieve.py`, `schemas/qa.py`, `services/qa_rate_limit.py`, `api/qa.py`, `tests/test_qa_ns44.py`, `ios ExploreHomeView/ExploreQAChatView/ExploreQAStore/ExploreQADTO`, `MainTabView`, `APIClient`, `ExploreQATests.swift`
- Notes: Explore chat cites 八字/紫微 facts; free 3/day vs premium unlimited; RAG + safety moderation; 402 → soft paywall (`deep_ai`). 17 NS-44 tests; full backend/tests **356** green. Notion NS-44 → Done.

## NS-43: Premium — StoreKit 2 subscription $7.99/mo (Phase 2)
- Completed: 2026-09-22
- Branch: feat/NS-43 → merged to main (PR #54)
- Files: `backend/app/services/storekit.py`, `backend/app/api/entitlements.py`, `backend/app/schemas/entitlements.py`, `backend/app/services/entitlements.py`, `backend/tests/test_storekit_ns43.py`, `ios/NorthStar/Models/SubscriptionCatalog.swift`, `StoreKitSubscriptionManager.swift`, `EntitlementStore.swift`, `SoftPaywallView.swift`, `EntitlementDTOs.swift`, `APIClient.swift`, `Config/NorthStar.storekit`, `StoreKitSubscriptionTests.swift`, `ios/project.yml`
- Notes: Monthly/yearly StoreKit 2 SKUs ($7.99 / $59.99); `POST /entitlements/verify` updates `premium_until`; restore via AppStore.sync; TW/HK/SG localized pricing; 水墨 paywall with plan picker + 恢復購買. 17 NS-43 tests; full backend/tests **339** green. Synced NS-154/155 into backlog. Notion NS-43 → Done.


## NS-51: Store listing and compliance (wellness framing)
- Completed: 2026-09-21
- Branch: feat/NS-51 → merged to main (PR #53)
- Files: `docs/store/listing_copy.json`, `privacy_policy.md`, `app_privacy_nutrition_labels.json`, `screenshot_checklist.md`, `testflight_beta_checklist.md`, `ios/NorthStar/PrivacyInfo.xcprivacy`, `Brand.swift`, `ProfileView.swift`, `TESTFLIGHT.md`, `StoreComplianceTests.swift`, `backend/tests/test_store_compliance_ns51.py`
- Notes: Wellness listing (no 算命/占卜); privacy policy never-sold / not-shared; Birth Date = App Functionality, Tracking = No; dark screenshot + TF checklists; Profile Privacy Policy link. 10 Linux smoke; backend/tests **322** green. Synced NS-146–153 into backlog. Notion NS-51 Status=Done.


## NS-50: Analytics — core funnel + retention events
- Completed: 2026-09-20
- Branch: feat/NS-50 → merged to main (PR #52)
- Files: `ios/NorthStar/Analytics/*`, call-site wiring (signup/birth/chart/daily/push/friend/paywall), `docs/analytics/core_funnel_dashboard.json`, `AnalyticsTests.swift`, `backend/tests/test_analytics_ns50.py`
- Notes: Mixpanel HTTP Track/Engage client via `MIXPANEL_TOKEN`; 8 core funnel events; growth dashboard for D7, DAU/MAU, dual-toggle. 8 Linux smoke + XCTest; full backend/tests **312** green. Notion NS-50 Status=Done; ACs checked.

## NS-31: 命盤 — 紫微 大限 timeline UI
- Completed: 2026-09-19
- Branch: feat/NS-31 → merged to main (PR #51)
- Files: `ios/NorthStar/Engine/ZiWei/DaxianEngine.swift`, `SiHuaOverlayEngine.swift`, `ZiWeiPalaceGridView.swift`, `DaxianTimelineTests.swift`, `backend/tests/test_daxian_timeline_ns31.py`
- Notes: Horizontal 大限 scroller (八字 大運 UX); tap updates palace rotation + 四化; current period highlighted; AI Phase-2 stub + `full_timelines` soft paywall. 6 Linux smoke + XCTest; full backend/tests **304** green. Notion NS-31 Status=Done; ACs checked.


## NS-30: 命盤 — 四化 overlay toggles + 三易合一
- Completed: 2026-09-18
- Branch: feat/NS-30 → merged to main (PR #50)
- Files: `ios/NorthStar/Engine/ZiWei/SiHuaOverlayLayer.swift`, `SiHuaOverlayEngine.swift`, `ZiWeiPalaceGridView.swift`, `ChartHomeView.swift`, `SiHuaOverlayTests.swift`, `backend/tests/test_sihua_overlay_ns30.py`
- Notes: Color-coded 本命(紅)/大限(綠)/流年(藍)/流月(橘) toggles; combine overlays; free tier 本命 only via `sihua_overlays` + SoftPaywall; 「三易合一」 when 流年 on. 12 Linux smoke + XCTest; full backend/tests **298** green. Notion NS-30 Status=Done; ACs checked.


## NS-19: 紫微 — 大限 / 流年 / 流月 / 流日 transits
- Completed: 2026-09-15
- Branch: feat/NS-19 → merged to main (PR #48)
- Files: `backend/engine/ziwei/transits.py`, `backend/engine/ziwei/__init__.py`, `backend/engine/data/ziwei_transits_reference.json`, `backend/engine/tests/test_ziwei_transits_ns19.py`
- Notes: 大限方向 = gender×年干陰陽; 起限虛歲 = 五行局; palace 逆布 for 大限/流年/流月/流日; transit 四化 (中州); current flags; 流時 Phase 2. 28 new tests; engine suite 627 green. Notion NS-19 Status=Done; ACs checked.


## NS-11: 八字 — 大運 / 流年 / 流月 timeline
- Completed: 2026-09-14
- Branch: feat/NS-11 → merged to main (PR #47)
- Files: backend/engine/bazi/dayun.py, bazi/__init__.py, data/bazi_dayun_reference.json, tests/test_bazi_dayun_ns11.py
- Notes: 起運 from gender×year-stem yin/yang (陽男陰女順行); 節距÷3; 10-year 大運 from month pillar; 流年 + 五虎遁 流月; current decade/年/月 flags; 4 golden cases. 24 new tests; engine suite 599 green. Synced NS-142/143 from Notion.

## NS-35: 合盤 — add friend + dual compatibility (1 friend MVP)
- Completed: 2026-09-11
- Branch: feat/NS-35 → merged to main (PR #44)
- Files: friendships API + compatibility_score, MatchHomeView, FriendshipDTOs, APIClient, MainTabView, MatchHomeTests, test_friendships_ns35.py
- Notes: Username/QR friend invites; free 1-friend limit; mutual chart-share permissions; dual 八字+紫微 scores for 愛情/友情/事業夥伴. 14 new tests; full backend 256 green. Synced NS-134/135 from Notion.

## NS-41: Design system — 水墨 tokens, type, motion
- Completed: 2026-09-10
- Branch: feat/NS-41 → merged to main (PR #43)
- Files: DesignTokens.swift, Theme.swift, InkMotion.swift, MajorStarIcons.swift, Asset Catalog colorsets (Ink/Cinnabar/Gold/Parchment), DesignSystemTests.swift, test_design_system_ns41.py
- Notes: Spec §4.1 tokens + Asset Catalog; Noto/PingFang/篆書 type contracts with fallbacks; dark default + light InkWash; Style modifiers; motion primitives (ink dissolve / 太極 / pillar flip / star shimmer); unique 十四主星 glyphs. 7 Linux smoke + XCTest; full backend 242 green. Synced NS-132/133 from Notion.

## NS-40: AI — dual-system daily insight prompts + safety
- Completed: 2026-09-09
- Branch: feat/NS-40 → merged to main (PR #42)
- Files: backend/app/ai/daily_insight.py, sample_library.py, data/approved_daily_lines.json, prompts/composer/safety/templates, daily_batch wire-up, test_daily_insight_ns40.py
- Notes: Jinja2 dual-transit prompts + system tone/safety; moderation rejects harmful outputs; approved push/daily QA library; zh-TW primary / EN stubbed; batch polish path. 14 new tests; full backend 235 green.

## NS-38: AI — star/palace interpretation cards
- Completed: 2026-09-07
- Branch: feat/NS-38 → merged to main (PR #40)
- Files: backend/app/ai/* (prompts, safety, composer, cache, service); POST /ai/interpret; iOS InterpretationCardLoader + sheets; tests
- Notes: Jinja2 prompts inject star/palace/brightness/四化; modern philosophical bilingual copy; death/illness/fear filter; repeated explanations cached. 11 new tests; app suite 204 + engine 560 green.

## NS-33: Daily reading batch job (Celery)
- Completed: 2026-09-04
- Branch: feat/NS-33 → merged to main (PR #37)
- Files: backend/app/celery_app.py, backend/app/tasks/daily_readings.py, backend/app/services/daily_batch.py, backend/app/services/daily_batch_sql.py, backend/app/daily_reading_cache.py, backend/app/observability.py, backend/requirements.txt, infra/docker-compose.yml, backend/tests/test_daily_batch_ns33.py
- Notes: Celery Beat hourly dispatch → ~4:00am per-timezone cohorts; generates transit_data + reading_text via NS-32 engine; Redis cache + daily_readings persistence; idempotent user+date; Sentry/ERROR alerting + autoretry. 28 new tests; app suite 170 + engine 560 green.

## NS-32: 每日 — unified daily fortune screen
- Completed: 2026-09-03
- Branch: feat/NS-32 → merged to main
- Files: backend/engine/daily/transit.py, backend/app/api/daily.py, backend/app/schemas/daily.py, backend/app/api/router.py, backend/tests/test_daily_transit_ns32.py, ios/NorthStar/Views/DailyHomeView.swift
- Notes: Backend daily transit engine merges 八字流日 (day 干支 × 日主 十神) + 紫微流日 (day branch → natal 流日宮). POST /daily/fortune returns unified scores 事業/財運/感情/健康, 宜忌, Co-Star-style one-liner. SwiftUI DailyHomeView adds 紫微流日 section. 30 new tests; full suite 702 green.

## NS-29: 命盤 — 紫微 12-palace grid (launch must-have)
- Completed: 2026-09-02
- Branch: feat/NS-29 → merged to main (PR #36)
- Files: StarBrightness.swift, ZiWeiGridLayout.swift, ZiWeiPalaceGridView.swift, DualChart.swift, ChartHomeView.swift, chart.py (brightness wire), ZiWeiPalaceGridTests.swift, test_ziwei_palace_grid_ns29.py
- Notes: Traditional 4×3 ring + center panel; 14 majors + MVP 輔/煞; brightness badges 廟…陷 with 水墨 glow/mute; tap star/palace sheets; API palace stars now carry brightness. Synced NS-116/117 from Notion. Linux smoke + engine brightness; full suite 672 green.

## NS-28: 命盤 — 八字 interactive chart view (launch must-have)
- Completed: 2026-09-01
- Branch: feat/NS-28 → merged to main
- Files: WuXingColors.swift, DayunEngine.swift, WuXingRadarView.swift, BaZiInteractiveChartView.swift, ChartHomeView.swift, BaZiInteractiveChartTests.swift, test_bazi_interactive_ns28.py
- Notes: Color-coded 四柱; 十神 overlay toggle; horizontal 大運 + 流年/流月 drill-down; 五行 radar; 神煞/格局/喜用神 wired. PR #35. Linux smoke 14 + full backend/tests 98 green; XCTest on macOS.


## NS-26: 命盤 — 雙盤 summary identity card
- Completed: 2026-08-30
- Branch: feat/NS-26 → merged to main
- Files: ios/NorthStar/Models/DualIdentitySummary.swift, DualIdentityCard.swift, ChartHomeView.swift, AppEnvironment.swift, ProfileView.swift, NatalBaZi.swift, DualIdentityCardTests.swift
- Notes: Persistent 「日主 · 命宮主星」 card always at top of 命盤; format matches engine/dual.py (e.g. 壬水 · 紫微天府); birth/定盤 invalidates stale chart so identity updates. Offline shows 日主 · 命宮 until 紫微 sync. PR #33. Linux smoke green; XCTest on macOS.

## NS-20: Unified chart API — serialize 八字 + 紫微 (launch must-have)
- Completed: 2026-08-28
- Branch: feat/NS-20 → merged to main
- Files: backend/app/chart_cache.py, backend/app/api/charts.py, backend/app/schemas/charts.py, backend/tests/test_charts_api.py, backend/requirements.txt, docs/api/charts_latency.md, backend/engine/ziwei/dingpan.py, backend/engine/ziwei/__init__.py
- Notes: POST /charts/generate returns dual 八字+紫微 with 日主·命宮主星 identity; Redis cache (memory fallback) by normalized birth+school; X-Cache HIT/MISS; OpenAPI ChartGenerateResponse/Identity; latency doc cached ≤50ms / cold ≤500ms p95. Fixed dual↔dingpan circular import. 9 chart API tests green.

## NS-23: Onboarding — 定盤輔助 (時辰 verify)
- Completed: 2026-08-27
- Branch: feat/NS-23 → merged to main
- Files: backend/engine/ziwei/dingpan.py, test_dingpan_ns23.py, charts API `/dingpan`, DingpanAssist.swift, DingpanAssistView.swift, OnboardingView, ProfileView, APIClient, DingpanAssistTests
- Notes: Current ± adjacent 時辰 variants; highlights 命宮/主星 changes; confirm updates birth clock; Profile re-opens sheet. Offline skeleton fallback. Engine suite 564 green.

## NS-22: Onboarding — birth data capture
- Completed: 2026-08-27
- Branch: feat/NS-22 → merged to main (PR #30)
- Files: OnboardingView, Shichen, BirthCity, LocalUserProfile, OnboardingTests, test_onboarding_ns22.py, project.yml 0.5.1/6, TESTFLIGHT.md
- Notes: Splash→Welcome→Gender→Date(西曆/農曆)→十二時辰(+exact optional)→city search. Gender required. Dark + one focus. TF candidate 0.5.1 (6).

## NS-04: Auth — Sign in with Apple + JWT session
- Completed: 2026-08-27
- Branch: feat/NS-04 → merged to main (PR #29)
- Files: backend/app/auth/**, backend/app/api/auth.py, backend/app/db.py, backend/app/schemas/auth.py, backend/tests/test_auth_ns04.py, ios/NorthStar/Auth/**, ios/NorthStar/Views/SignInView.swift, ios/NorthStar/NorthStar.entitlements, ios/NorthStarTests/AuthSessionTests.swift, stories/backlog.json, stories/sync.md
- Notes: Apple mock/live verify → user upsert → JWT; protected /auth/me; iOS Sign in with Apple + logout clears local session; Firebase stub for Google/WeChat. 13 auth tests; app suite 59 green. Synced NS-88–105 from Notion.

## NS-01: Scaffold iOS (SwiftUI) + FastAPI backend
- Completed: 2026-07-28
- Branch: cursor/ns-01-scaffold-4be2 → merged to main (PR #1)
- Files: ios/**, backend/**, config/**, .github/workflows/ci.yml, README.md
- Notes: XcodeGen SwiftUI app (iOS 17+), FastAPI `/health`, shared env pattern, CI for API tests + Swift smoke.

## NS-02: Provision AWS infra (ECS, Postgres, Redis, S3)
- Completed: 2026-07-30
- Branch: feat/NS-02 → merged to main
- Files: infra/docker-compose.yml, infra/terraform/**, backend/Dockerfile, backend/app/observability.py, backend/tests/test_infra_ns02.py, config/env.staging.example, stories/**, README.md, .gitignore
- Notes: Staging IaC in ap-southeast-1 (Postgres 16, Redis 7, ECS Fargate, S3+CloudFront, Secrets Manager, CloudWatch/Datadog/Sentry hooks). Local docker-compose data plane. Secrets not committed. 22 pytest tests green.

## NS-03: Define core DB schema (users, charts, readings, friendships)
- Completed: 2026-07-30
- Branch: feat/NS-03 → merged to main (PR #2)
- Files: backend/app/models/**, backend/alembic/**, backend/alembic.ini, backend/tests/test_schema.py, backend/requirements.txt, backend/Dockerfile
- Notes: SQLAlchemy models + Alembic revision `20260730_ns03`. JSONB dual 八字/紫微 `chart_json`, birth precision enum, indexes on user_id + reading_date. Staging apply documented; 21 schema tests + full suite 43 green.

## NS-05: Lunar converter — Gregorian ↔ 農曆 + leap months
- Completed: 2026-07-30
- Branch: feat/NS-05 → merged to main (PR #3)
- Files: backend/engine/calendar/lunar.py, backend/engine/tests/test_lunar.py, backend/engine/__init__.py, backend/engine/calendar/__init__.py, backend/requirements.txt, backend/requirements-dev.txt, backend/pytest.ini
- Notes: Shared 農曆 module via 壽星天文曆 (`sxtwl`); 閏月 + round-trip 1900–2100; cross-validated vs sxtwl + zhdate. 45 lunar tests; full suite 88 green.

## NS-06: 24 節氣 boundary detection to the minute
- Completed: 2026-07-30
- Branch: feat/NS-06 → merged to main (PR #4)
- Files: backend/engine/calendar/solar_terms.py, backend/engine/tests/test_solar_terms.py, stories/backlog.json, stories/sync.md
- Notes: 壽星天文曆 via sxtwl; minute-precision 北京時間; month pillars use 節 only (not 中氣). 28 solar-term tests; full suite 116 green. Backlog synced with Notion NS-53–58.

## NS-07: 真太陽時 correction from birth longitude
- Completed: 2026-07-30
- Branch: feat/NS-07 → merged to main (PR #5)
- Files: backend/engine/calendar/true_solar_time.py, backend/engine/tests/test_true_solar_time.py, stories/sync.md
- Notes: Longitude offset (4 min/°) + NOAA Equation of Time; civil time uses standard (non-DST) IANA offset. Alex HK −23m longitude class; golden cities Taipei/HK/Singapore. 30 new tests; engine suite 103 green.

## NS-08: Stem-branch layer — 天干地支 + 納音五行
- Completed: 2026-07-31
- Branch: feat/NS-08 → merged to main (PR #6)
- Files: backend/engine/calendar/stem_branch.py, backend/engine/tests/test_stem_branch.py
- Notes: Shared 四柱干支 from corrected datetime — year at 立春, month via 節+五虎遁, day via sxtwl, hour via 五鼠遁; 納音 lookup; JSON serializer with 五行 element colors. 36 new tests; engine suite 139 green.

## NS-09: 八字 — 四柱排盤 core
- Completed: 2026-08-01
- Branch: feat/NS-09 → merged to main (PR #7)
- Files: backend/engine/bazi/__init__.py, backend/engine/bazi/chart.py, backend/engine/data/bazi_chart.schema.json, backend/engine/data/bazi_reference_charts.json, backend/engine/tests/test_bazi_chart.py, backend/engine/__init__.py
- Notes: Solar/lunar birth + gender + location → 真太陽時 → 節氣 stem-branch 四柱; documented JSON schema; 22 reference charts (day vs sxtwl). Alex day 乙未 (not mock 丙午). 70 new tests; engine suite 209 green.

## NS-10: 八字 — 十神 + 五行力量 + 日主強弱
- Completed: 2026-08-02
- Branch: feat/NS-10 → merged to main (PR #8)
- Files: backend/engine/bazi/ten_gods.py, backend/engine/bazi/strength.py, backend/engine/bazi/chart.py, backend/engine/bazi/__init__.py, backend/engine/data/bazi_chart.schema.json, backend/engine/tests/test_bazi_ten_gods_strength.py
- Notes: 十神 for all stems vs 日主; 藏干-weighted 五行 ratios; documented 得令/得地/得勢 → 身強/偏強/中和/偏弱/身弱. Wired into chart JSON. 20 new tests; engine suite 229 green.

## NS-13: 紫微 — 命宮/身宮定位 + 十二宮 layout
- Completed: 2026-08-04
- Branch: feat/NS-13 → merged to main (PR #9)
- Files: backend/engine/ziwei/__init__.py, backend/engine/ziwei/palaces.py, backend/engine/data/ziwei_palace_reference.json, backend/engine/tests/test_ziwei_palaces.py, backend/engine/__init__.py
- Notes: Classical 寅上起正月安命身; 逆布十二宮 with AC labels; `ming_gong_position` = 地支 index 子=0…亥=11. 12 golden reference cases + full month×時辰 grid. Engine suite 404 green.

## NS-14: 紫微 — 五行局判定
- Completed: 2026-08-05
- Branch: feat/NS-14 → merged to main (PR #10)
- Files: backend/engine/ziwei/bureau.py, backend/engine/ziwei/__init__.py, backend/engine/data/ziwei_bureau_reference.json, backend/engine/tests/test_ziwei_bureau.py
- Notes: 命宮干支 via 五虎遁(年干)+命宮地支 → 納音五行 → 水二/木三/金四/土五/火六. Jordan mock 木三局 for 戊年巳命 is narrative; engine 土五局 (丁巳·沙中土). 22 new tests; engine suite 426 green.

## NS-15: 紫微 — 十四主星 placement
- Completed: 2026-08-06
- Branch: feat/NS-15 → merged to main (PR #11)
- Files: backend/engine/ziwei/major_stars.py, backend/engine/ziwei/__init__.py, backend/engine/data/ziwei_major_stars_reference.json, backend/engine/tests/test_ziwei_major_stars.py
- Notes: Classical 安紫微 odd/even from 寅; 紫微系逆布 (−1/−3/−4/−5/−8); 天府=(4−紫微)%12; 天府系順布. 30 snapshot charts + full 5×30 lookup. 20 new tests; engine suite 446 green.

## NS-16: 紫微 — 輔星 / 煞星 placement
- Completed: 2026-08-07
- Branch: feat/NS-16 → merged to main (PR #13)
- Files: backend/engine/ziwei/auxiliary_stars.py, backend/engine/ziwei/__init__.py, backend/engine/data/ziwei_auxiliary_stars_reference.json, backend/engine/tests/test_ziwei_auxiliary_stars.py, stories/backlog.json, stories/sync.md
- Notes: Classical 安星訣 for MVP 6 輔星 + 6 煞星; 祿存 internal for 羊陀; Phase 2 雜曜 catalog documented; 16 snapshots; 20 new tests; engine suite 466 green. Backlog appended NS-59–69 from Notion.

## NS-17: 紫微 — 四化飛星 (中州派 default)
- Completed: 2026-08-08
- Branch: feat/NS-17 → merged to main (PR #14)
- Files: backend/engine/ziwei/sihua.py, backend/engine/ziwei/__init__.py, backend/engine/data/ziwei_sihua_reference.json, backend/engine/tests/test_ziwei_sihua.py
- Notes: 中州派 birth-year 天干 → 祿權科忌 for all 10 stems; serialize + tag stars in chart JSON; school key stored (三合派/custom = Phase 2 / NS-48). 15 new tests; engine suite 481 green.

## NS-18: 紫微 — 星曜亮度 lookup
- Completed: 2026-08-09
- Branch: feat/NS-18 → merged to main (PR #17)
- Files: backend/engine/ziwei/brightness.py, backend/engine/ziwei/__init__.py, backend/engine/data/ziwei_brightness_reference.json, backend/engine/tests/test_ziwei_brightness.py
- Notes: Classical 14×12 廟旺得利平不陷 table (寅-first source rotated to 子=0); serialize + tag for chart JSON; table_version=1; 14 new tests; engine suite 495 green. Backlog synced NS-70–78 from Notion.


## NS-21: Engine validation suite vs reference charts
- Completed: 2026-08-12
- Branch: feat/NS-21 → merged to main
- Files: backend/engine/validation/**, backend/engine/data/ziwei_full_chart_snapshots.json, backend/engine/tests/test_engine_validation.py, docs/engine/golden-cases.md, .github/workflows/ci.yml, stories/backlog.json, stories/sync.md
- Notes: 25 full 紫微 goldens (every MVP star × 12 palaces) + 22 八字 cases; path-level VALIDATION MISMATCH diffs; regenerate module + domain-expert process doc; CI dedicated validation step. 57 new tests; engine suite 552 green. Backlog appended NS-79–87 from Notion.

## NS-25: App shell — 5-tab navigation
- Completed: 2026-08-29
- Branch: feat/NS-25 → merged to main (PR #31)
- Files: ios/NorthStar/Navigation/AppTab.swift, AppNavigationStore.swift, InkTabBarAppearance.swift, ios/NorthStar/Views/MainTabView.swift, NorthStarApp.swift, RootView.swift, Info.plist, ios/NorthStarTests/AppTabShellTests.swift, stories/backlog.json, stories/sync.md
- Notes: Spec §3.2 order 命盤/每日/合盤/探索/我的; tab persistence + northstar:// deep links; 水墨 tab bar; Explore placeholder; dual 八字+紫微 on 命盤. Synced Notion NS-106…NS-111 into backlog.

## NS-27: 命盤 — 八字 / 紫微 toggle (launch must-have)
- Completed: 2026-08-31
- Branch: feat/NS-27 → merged to main (PR #34)
- Files: ios/NorthStar/Navigation/ChartSystem.swift, ChartSystemStore.swift, Views/ChartSystemSegmentedControl.swift, ChartHomeView.swift, NorthStarApp.swift, AppTab.swift, NorthStarTests/ChartSystemToggleTests.swift, AppTabShellTests.swift, backend/tests/test_chart_system_ns27.py, .github/workflows/ci.yml
- Notes: Session-scoped ChartSystemStore (in-memory) drives [八字]|[紫微] segmented control; smooth 0.28s content transition; persists across tab switches within process. Synced NS-112/113 from Notion. 10 Linux AC smoke tests + XCTest suite for macOS.

## NS-34: Push — daily personalized notification
- Completed: 2026-09-05
- Branch: feat/NS-34 → merged to main
- Files: backend push API/services/tasks/migration/tests; iOS PushNotificationService, entitlements, APIClient, onboarding/profile hooks, dual-system copy
- Notes: APNs device registration + ~08:00 local dispatch after daily reading batch; copy merges 八字+紫微 without fear language; opt-in in onboarding + Profile toggle.

## NS-37: Profile — birth data, prefs, multi-charts
- Completed: 2026-09-06
- Branch: feat/NS-37 → merged to main
- Files: ios ProfileView/BirthDataEditorView/AppPreferencesStore/ActiveProfileStore/LocalUserProfile; APIClient profile settings; backend /profile/settings; tests
- Notes: Edit birth → applyBirthDataChange regenerates charts; 定盤輔助 kept; notification prefs; zh-TW/en stub + dark/light (default dark); saved charts self+1 via ActiveProfileStore.

## NS-39: AI — RAG knowledge base for 命理 interpretations
- Completed: 2026-09-08
- Branch: feat/NS-39 → merged to main (PR #41)
- Files: backend/app/ai/rag/**, curated_corpus.json, prompts/templates, service.py, daily_batch.py, knowledge_chunk model, alembic 20260908_ns39, api/rag.py, tests/test_rag_ns39.py
- Notes: Curated 紫微/八字 chunks by (star,palace,aspect)/十神; pgvector(64) migration + in-memory store; retrieval in daily+card prompts; expert review workflow. 17 new tests; backend suite 221 green. Synced NS-128/129 into backlog.

## NS-36: 合盤 — scoring engine (八字 + 紫微)
- Completed: 2026-09-12
- Branch: feat/NS-36 → merged to main (PR #45)
- Files: backend/engine/compatibility/*, backend/app/services/compatibility_score.py, backend/app/schemas/friendships.py, backend/engine/tests/test_compatibility_ns36.py, backend/tests/test_compatibility_ns36.py
- Notes: Dual 合盤 relationship engine — 八字 五行互補/天干合/地支合沖刑害 + 紫微 命宮主星配對/夫妻宮交叉/四化互飛; overall + 愛情/友情/事業夥伴. 19 new tests; full suite 835 green. Synced NS-136–139 into backlog.

## NS-42: Freemium entitlements — $7.99/mo soft paywall
- Completed: 2026-09-13
- Branch: feat/NS-42 → merged to main (PR #46)
- Files: backend entitlements service/schemas/API + tests; iOS EntitlementDTOs/EntitlementStore/SoftPaywallView; Profile/BaZi/MatchHome gates; APIClient; AppEnvironment; NorthStarApp
- Notes: Free keeps dual natal + daily + 1 friend + summaries; soft paywall shows $7.99/mo; sync via premium_until (StoreKit = NS-43). 16 entitlement tests; backend/tests 276 green. Synced NS-140/141 into backlog.

## NS-24: Onboarding — dual chart reveal animation
- Completed: 2026-09-16
- Branch: feat/NS-24 → merged to main (PR #49)
- Files: ios/NorthStar/Onboarding/DualChartRevealModel.swift, ios/NorthStar/Views/DualChartRevealView.swift, ios/NorthStar/Views/OnboardingView.swift, ios/NorthStarTests/DualChartRevealTests.swift, backend/tests/test_dual_chart_reveal_ns24.py, backend/tests/test_onboarding_ns22.py
- Notes: After 定盤, staged reveal — 八字四柱 card-flip → 紫微十二宮 radial build → 五行+命宮主星 summary; loading/error + reduce-motion. 10 Linux AC smoke tests; backend/tests 286 green. Synced NS-144/145 into backlog.


## NS-47: Explore — 命理學堂 glossary (Phase 2)
- Completed: 2026-09-26
- Branch: feat/NS-47 → merged to main (PR #58)
- Files: backend/app/content/glossary/**, backend/app/services/glossary.py, backend/app/schemas/glossary.py, backend/app/api/glossary.py, backend/app/api/router.py, backend/tests/test_glossary_ns47.py, ios GlossaryDTO/Service/AcademyView, ExploreHomeView, InterpretationCardLoader, ShenShaSection, GlossaryAcademyTests.swift
- Notes: Markdown CMS (8 categories + comparison + 14 stars + 12 palaces); GET /glossary + resolve; Explore 命理學堂 UI; chart-tap 「學多一點」. 19 new tests; backend/tests **411** green. Synced NS-160–163.

## NS-48: Settings — 四化派別 configuration (Phase 2)
- Completed: 2026-09-27
- Branch: feat/NS-48 → merged to main (PR #59)
- Files: backend/engine/ziwei/sihua.py, chart.py, dual.py, ziwei_sihua_reference.json, profile settings API/schemas, chart_cache, iOS AppPreferencesStore/SiHuaSchoolSettingsView/ProfileView/LocalUserProfile/DualChart/SiHuaOverlayEngine, tests
- Notes: 中州派 default; 三合派 alternate 化科 for 戊/庚/壬; custom stem→祿權科忌 UI + API; chart regenerate on apply. Engine 640 + backend/tests 424 green (26 new NS-48).

## NS-57: Implement ZWDS Star Distribution Engine
- Completed: 2026-10-04
- Branch: feat/NS-57 → merged to main (PR #69)
- Files: backend/engine/ziwei/stars.py, backend/engine/tests/test_ziwei_stars.py, stories/backlog.json, stories/sync.md
- Notes: Compose NS-14→18 into distribute_stars; majors + MVP 輔煞 (地劫/地空 alert tags) + Phase-2 雜曜 (26) → chart_json.ziwei.palaces[] with id/class/brightness/tags; malefics_by_domain for NS-58. 44 new tests; engine suite **760** green. Synced NS-178/179.

## NS-59: Implement Agent skills
- Completed: 2026-10-06
- Branch: feat/NS-59 → merged to main (PR #71)
- Files: AGENTS.md, .cursor/rules/project.mdc, backend/tests/test_agents_skills_ns59.py, stories/backlog.json, stories/sync.md
- Notes: Captured AGENTS.md architecture principles for 北辰 automation (simplest E2E, remove obsolete paths, prefer existing deps, layered modular growth). Always-on Cursor project rule mirrors skills. Synced NS-182–185. 6 acceptance tests green.

## NS-60: Home — one-tap morning life-guidance ritual
- Completed: 2026-10-07
- Branch: feat/NS-60 → merged to main (PR #72)
- Files: ios/NorthStar/Models/MorningRitualState.swift, ios/NorthStar/Views/MorningRitualCTA.swift, ios/NorthStar/Views/ChartHomeView.swift, ios/NorthStar/Analytics/AnalyticsEvent.swift, ios/NorthStar/Analytics/AnalyticsService.swift, ios/NorthStarTests/MorningRitualTests.swift, ios/NorthStarTests/AnalyticsTests.swift, backend/tests/test_morning_ritual_ns60.py, stories/backlog.json, stories/sync.md
- Notes: 命盤 Home hero CTA 「今日指引」 with 日主·命宮主星 chip; calm loading/empty/error bilingual copy; deep-link to Daily (NS-32); `morning_ritual_tap` analytics. 14 Linux AC smoke tests green.

## NS-62: Widgets — glanceable daily guidance (Home/Lock)
- Completed: 2026-10-09
- Branch: feat/NS-62 → merged to main (PR #74)
- Files: ios/NorthStarWidget/**, ios/NorthStar/Widgets/**, entitlements + project.yml, AnalyticsEvent/Service, DailyHomeView, NorthStarApp, WidgetDailyTests, backend/tests/test_widgets_ns62.py, stories sync
- Notes: WidgetKit small+medium with 日主·命宮 + one-liner; App Group publish from Daily; deep-link `from=widget`; stale 「資料稍歇」; free career-only vs premium four-score strip; `widget_tap`. 20 Linux AC smoke tests green. Synced NS-188/189.

## NS-66: Evening — optional wind-down reflection card
- Completed: 2026-10-13
- Branch: feat/NS-66 → merged to main (PR #78)
- Files: ios/NorthStar/Models/EveningWindDown.swift, EveningJournalEntry.swift, Views/EveningWindDownCard.swift; PushCadenceSettings/DailyReminderScheduler; ProfileView/DailyHomeView/NorthStarApp; Analytics; EveningWindDownTests; backend/tests/test_evening_wind_down_ns66.py; stories sync
- Notes: Opt-in Profile 「晚間收心」(default OFF) + 19/20/21 window; Daily reflection question + dual-reading sentence; local evening notification gated by toggle/window/cap; private SwiftData journal (no social share). Synced NS-196–199. **6** NS-66 Linux smoke tests green.

## NS-67: 合盤 — relationship conversation starters
- Completed: 2026-10-14
- Branch: feat/NS-67 → merged to main (PR #79)
- Files: ios/NorthStar/Models/HepanConversationPrompt.swift, HepanConversationPromptCard.swift; MatchHomeView; AnalyticsEvent/Service; HepanConversationPromptTests; backend/tests/test_hepan_conversation_prompts_ns67.py; stories sync
- Notes: Day-bound 「今日可聊」 prompts from dual 八字×紫微 overlap; optional share (prompt text only); ban list vs bad-match ranking on push/home; analytics `hepan_prompt_view` / `hepan_prompt_share`. **4** NS-67 Linux smoke tests green.


## NS-68: Explore — 循序命理學堂 (personal layered path)
- Completed: 2026-10-15
- Branch: feat/NS-68 → merged to main (PR #80)
- Files: ExplorePathModule.swift, ExplorePathCard.swift, ExploreLessonView.swift, ExploreHomeView.swift, AnalyticsEvent/Service, ExplorePathTests.swift, backend/app/content/explore_path/modules.json, backend/tests/test_explore_path_ns68.py, stories sync/backlog
- Notes: Fixed progressive path (十二宮→十四主星→日主五行→四化) with my-chart grounding, one unlock/day, 「學完了」 finite end, explore_lesson_* analytics. Stub JSON does not replace NS-47. Synced NS-200/201. **8** Linux smoke tests green.


## NS-69: Explore ↔ 命盤 — contextual learn / see-on-chart handoff
- Completed: 2026-10-16
- Branch: feat/NS-69 → merged to main (PR #81)
- Files: ChartExploreHandoff.swift, ChartExploreHandoffStore.swift, GlossaryAcademyView/InterpretationCardLoader/ShenShaSection/BaZiInteractiveChartView, ExploreLessonView/ExploreHomeView/ChartHomeView, NorthStarApp, AnalyticsEvent/Service, ChartExploreHandoffTests.swift, backend/tests/test_chart_explore_handoff_ns69.py, stories sync/backlog
- Notes: Bidirectional finite handoff via glossary_key; 「了解這個概念」 / 「回到我的盤」; dual nudge once; calm missing stub; analytics chart_to_explore / explore_to_chart / dual_explain_toggle. Synced NS-202/203. **8** Linux smoke tests green.

## NS-70: Retention — intentional Pause ritual (agency mute)
- Completed: 2026-10-17
- Branch: feat/NS-70 → merged to main (PR #82)
- Files: GuidancePause.swift, GuidancePauseSheet.swift, ProfileView/RootView, DailyReminderScheduler, EveningWindDown, WidgetDailyPayload/Publisher, DailyGuidanceWidget, Analytics, APIClient, PushNotificationService; backend push_cadence/dispatch/schemas/api; test_guidance_pause_ns70.py, GuidancePauseTests.swift; stories sync/backlog
- Notes: Profile 暫停每日指引 (3/7/14/自訂); suppress morning+evening while paused; 「暫停至」+提早恢復; resume → NS-65 welcome; widget 「暫停中」; pause_until API; analytics pause_*; no subscription/chart delete. Synced NS-204/205. **9** Linux smoke tests green.


## NS-71: Retention — long-gap episodic re-entry (14+ days)
- Completed: 2026-10-18
- Branch: feat/NS-71 → merged to main (PR #83)
- Files: ios/NorthStar/Models/ReentryPolicy.swift, LongGapReentry.swift, Views/LongGapReentrySheet.swift, RootView.swift, WelcomeBackModel.swift, GuidancePause.swift, AnalyticsEvent/Service, LongGapReentryTests.swift, AnalyticsTests/WelcomeBackTests updates, backend/tests/test_long_gap_reentry_ns71.py, stories sync/backlog
- Notes: ReentryPolicy routes short (≥2 NS-65) vs long (≥14) quiet gaps; episodic today-only sheet with identity + warm welcome + CTA; optional last-card glance; Pause resume ≥14 prefers long-gap; analytics long_gap_reentry_*. Synced NS-206/207. **7** Linux smoke tests green.

## NS-78: Morning — finite 「今日已讀」 ritual complete state
- Completed: 2026-10-20
- Branch: feat/NS-78 → merged to main (PR #85)
- Files: ios/NorthStar/Models/MorningRitualComplete.swift, Views/MorningRitualCompleteFooter.swift, Views/DailyHomeView.swift, AnalyticsEvent/Service, MorningRitualCompleteTests.swift, WelcomeBackTests/AnalyticsTests updates, backend/tests/test_morning_ritual_complete_ns78.py, stories sync/backlog
- Notes: Local-day MorningRitualStore; identity+insight+explicit 「今日已讀」; soft ink-fade done banner; no streak chrome; max 1 quiet secondary nudge; analytics morning_ritual_complete. Synced NS-210–213. **8** Linux smoke tests green.

## NS-79: Deploy chart API to Fly.io (sin, scale-to-zero)
- Completed: 2026-10-21
- Branch: feat/NS-79 → merged to main (PR #86)
- Files: backend/fly.toml, backend/FLY.md, backend/scripts/fly_deploy.sh, backend/app/chart_cache.py, config/env.fly.example, backend/tests/test_fly_deploy_ns79.py, stories sync/backlog
- Notes: Tier-1 Fly host `northstar-api` (sin, scale-to-zero); no Postgres/Redis; empty REDIS_URL → memory chart cache; iOS Staging/Release already → `https://northstar-api.fly.dev`. **11** NS-79 tests green. Owner must run `fly auth login && ./scripts/fly_deploy.sh` once — cloud agent has no Fly token; live `/health` was hung pre-redeploy.

## NS-87: Push — user-chosen morning send time (ritual clock)
- Completed: 2026-10-23
- Branch: feat/NS-87 → merged to main (PR #88)
- Files: PushCadenceSettings morning clock + DailyReminderScheduler; Profile 「晨間提醒時間」 DatePicker; PushNotificationService / APIClient morning_send_time; AnalyticsEvent/Service; push schemas/api/cadence/dispatch/tasks; MorningReminderTimeTests + test_morning_send_time_ns87.py; stories sync/backlog
- Notes: Default 08:00 local ritual clock; quiet-hours clamp + inline hint; same-session reschedule; APNs prefs + per-user morning_send_hour dispatch; analytics push_send_time_set / push_scheduled_at; invitation copy. Synced NS-218/219. **12** NS-87 Linux smoke tests green.

## NS-88: Daily — scores as weather / agency (not casino meters)
- Completed: 2026-10-24T16:06:32Z
- Branch: feat/NS-88 → merged to main
- Files: ios/NorthStar/Models/DailyWeatherScore.swift, ios/NorthStar/Views/DailyWeatherScoreStrip.swift, ios/NorthStar/Views/DailyHomeView.swift, ios/NorthStar/Analytics/AnalyticsEvent.swift, ios/NorthStar/Analytics/AnalyticsService.swift, ios/NorthStarTests/DailyWeatherScoreTests.swift, backend/tests/test_daily_weather_scores_ns88.py, stories/backlog.json, stories/sync.md
- Notes: Replaced casino numeric TabView with ink/gold 「今日氣象」 bands; focus domain from engine focus tag stays free; tap why-line uses 日主×流日; analytics daily_score_tap / daily_score_focus_view; 9 Linux smoke tests green. PR #89.

## NS-90: 合盤 — consent-first invite accept (QR / link)
- Completed: 2026-10-26T16:20:00Z
- Branch: feat/NS-90 → merged to main (PR #91)
- Files: backend/app/services/friendships.py, schemas/friendships.py, api/friendships.py, tests/test_hepan_invite_ns90.py; ios HepanInvite.swift, HepanInviteEmptyState.swift, MatchHomeView, FriendshipDTOs, APIClient, AnalyticsEvent/Service, HepanInviteTests; stories sync/backlog
- Notes: Opaque `northstar://hepan/invite/{token}` (no birth/chart payload); accept-before-score; ≤7d quiet expiry + resend; revoke clears share; contacts opt-in never auto-sends; empty CTA 「邀請好友合盤」; analytics hepan_invite_*. Synced NS-222–223. **17** NS-90 tests green (+14 NS-35 still green).

## NS-91: 合盤 — relationship lens (友情 default · agency switch)
- Completed: 2026-10-27T16:09:40Z
- Branch: feat/NS-91 → merged to main (PR #92)
- Files: ios/NorthStar/Models/HepanRelationshipLens.swift, ios/NorthStar/Views/HepanRelationshipLensControl.swift, ios/NorthStar/Views/MatchHomeView.swift, ios/NorthStar/Models/HepanConversationPrompt.swift, ios/NorthStar/Analytics/AnalyticsEvent.swift, ios/NorthStar/Analytics/AnalyticsService.swift, ios/NorthStarTests/HepanRelationshipLensTests.swift, ios/NorthStarTests/AnalyticsTests.swift, backend/tests/test_hepan_relationship_lens_ns91.py, stories/backlog.json, stories/sync.md
- Notes: Segmented 友情/愛情/事業夥伴 lens; same-session switch retargets headline, factor emphasis, 「今日可聊」 without reload; ban 不合婚/大凶/不宜往來; analytics hepan_lens_view / hepan_lens_switch; per-friend lens memory. Synced NS-224–225. **5** NS-91 Linux smoke tests green (+4 NS-67 still green).

## NS-93: Onboarding — defer friends & strip mid-flow OS permission
- Completed: 2026-10-29
- Branch: feat/NS-93 → merged to main
- Files: OnboardingFriendsTeaser.swift, OnboardingFriendsTeaserSheet.swift, OnboardingView.swift, AnalyticsEvent/Service, OnboardingFriendsDeferTests.swift, test_onboarding_defer_friends_ns93.py, docs/onboarding/ns93-permission-deferral.md, NS-92/NS-34 companion test updates, stories/*
- Notes: Optional friends teaser (「有空再邀請」); no mid-onboarding requestAuthorization; NS-34 timing superseded by NS-86; analytics onboarding_friends_skipped|started|os_permission_blocked; QA checklist for notDetermined. PR #94.

## NS-94: Explore — first-open 「從你的盤開始」 anti-feed landing
- Completed: 2026-10-30
- Branch: feat/NS-94 → merged to main (PR #95)
- Files: ios/NorthStar/Models/ExploreLanding.swift, ios/NorthStar/Views/ExploreLandingView.swift, ios/NorthStar/Views/ExploreHomeView.swift, ios/NorthStar/Analytics/AnalyticsEvent.swift, ios/NorthStar/Analytics/AnalyticsService.swift, ios/NorthStarTests/ExploreLandingTests.swift, backend/tests/test_explore_landing_ns94.py, stories/backlog.json, stories/sync.md
- Notes: First-run Explore shows identity-grounded landing (日主·命宮 + 「從你的盤開始」 + 「學這一小步」 → NS-68). 「稍後再說」 → calm stub. After first complete → path progress. Analytics explore_first_open / explore_landing_cta / explore_landing_dismiss. Synced NS-230…233.


## NS-95: Daily — 「這是什麼」 term chips → finite Explore explain
- Completed: 2026-10-31T16:12:54Z
- Branch: feat/NS-95 → merged to main (PR #96)
- Files: ios/NorthStar/Models/DailyTermChip.swift, Views/DailyTermChipRow.swift, DailyTermExplainSheet.swift, DailyHomeView.swift; AnalyticsEvent/Service; DailyTermChipTests.swift; backend/tests/test_daily_term_chips_ns95.py; stories sync/backlog
- Notes: Cap-3 jargon chips under Daily insight; 「這是什麼」 sheet with ≤120字 agency explain + 「在你盤上」 grounding; calm stub 「之後會補上」; 「學多一點」 via NS-69 glossary_key → Explore; VoiceOver 「這是什麼：{term}」; analytics daily_term_*; no first-sheet paywall / auto-chain / unread badges. **10** Linux smoke tests green. Next → NS-96.


## NS-96: Retention — soft widget-install education after first Daily value
- Completed: 2026-11-01T16:07:37Z
- Branch: feat/NS-96 → merged to main (PR #97)
- Files: WidgetInstallEducation.swift, WidgetInstallEducationSheet.swift, DailyHomeView.swift, AnalyticsEvent/Service, WidgetInstallEducationTests.swift, backend/tests/test_widget_install_education_ns96.py, stories sync/backlog
- Notes: One-time calm sheet after 「今日已讀」; skip Pause + active WidgetKit config; Lock/Home optional teaser; analytics widget_edu_* (+ optional widget_installed once). Synced NS-234/235. **6** Linux smoke tests green. Next → NS-97.

## NS-97: Retention — evening soft-enable after 「今日已讀」
- Completed: 2026-11-02T16:09:00Z
- Branch: feat/NS-97 → merged to main (PR #98)
- Files: EveningSoftEnable.swift, EveningSoftEnableSheet.swift, DailyHomeView.swift, ColdOpenDaypartPolicy.swift, RootView.swift, AnalyticsEvent/Service, EveningSoftEnableTests.swift, ColdOpenDaypartTests/AnalyticsTests updates, test_evening_soft_enable_ns97.py, test_cold_open_daypart_ns77.py, stories sync/backlog
- Notes: Soft invite after 「今日已讀」 while NS-66 evening OFF; accept enables wind-down + hour picker (no OS permission); one retry ≥7d after decline; evening cold-open (19–22) lands Daily when opted in; analytics evening_soft_enable_* / evening_cold_open. Synced NS-236/237. **7** NS-97 Linux smoke tests green (+14 NS-77/96 still green). Next → NS-98.

## NS-98: Morning — same-day re-open 「已收到」 calm glance
- Completed: 2026-11-03T16:10:41Z
- Branch: feat/NS-98 → merged to main (PR #99)
- Files: ios/NorthStar/Models/SameDayReopenGlance.swift, ios/NorthStar/Views/SameDayReopenGlanceView.swift, ios/NorthStar/Views/DailyHomeView.swift, ios/NorthStar/Navigation/AppNavigationStore.swift, ios/NorthStar/Analytics/AnalyticsEvent.swift, ios/NorthStar/Analytics/AnalyticsService.swift, ios/NorthStarTests/SameDayReopenGlanceTests.swift, backend/tests/test_same_day_reopen_glance_ns98.py, stories/backlog.json, stories/sync.md
- Notes: After NS-78 「今日已讀」, same-local-day Daily opens show identity + takeaway 「已收到」 glance with 「展開今日」; section deep-links force expand; midnight day-key reset via NS-78; analytics `same_day_reopen_glance` + `expanded`; offline takeaway cache. Linux smoke 7 green (+ NS-77/96/97 still green). Synced NS-238…241.

## NS-99: Morning — first-viewport 「今日一句」 skim hierarchy
- Completed: 2026-11-04T16:25:00Z
- Branch: feat/NS-99 → merged to main (PR #100)
- Files: ios/NorthStar/Models/MorningLead.swift, Views/MorningLeadView.swift, Views/DailyHomeView.swift, AnalyticsEvent/Service, MorningLeadTests.swift, backend/tests/test_morning_lead_ns99.py, stories sync/backlog
- Notes: Unread Daily first viewport = brand + 日主·命宮 + one dual-aware guidance sentence + ≤1-line support + 「八字 · 紫微」 peek + soft 「今日已讀」; scores/宜忌 below fold; calm skeleton; analytics daily_first_viewport_impression / dual_peek_tap / time_to_first_guidance_ms. **9** Linux smoke tests green (+ NS-77/78/95/98 still green). Next → NS-100.


## NS-103: Daily — Phase-1 soft share of 「今日一句」 (system share / copy)
- Completed: 2026-11-08
- Branch: feat/NS-103 → merged to main
- Files: ios/NorthStar/Models/DailySoftShare.swift, ios/NorthStar/Views/DailySoftShareBar.swift, ios/NorthStar/Views/DailyHomeView.swift, ios/NorthStar/Analytics/AnalyticsEvent.swift, ios/NorthStar/Analytics/AnalyticsService.swift, ios/NorthStarTests/DailySoftShareTests.swift, backend/tests/test_daily_soft_share_ns103.py, stories/backlog.json, stories/sync.md
- Notes: Soft share + copy of Daily lead (optional identity, one sentence, optional support). Below-fold only; never auto-prompt. Bans fear/FOMO/upsell dumps. Analytics outside coreFunnel. IG Stories cards remain NS-46. PR #104. Synced NS-248–249.

## NS-104: 合盤 — soft invite after first Daily value (post-defer)
- Completed: 2026-11-09
- Branch: feat/NS-104 → merged to main
- Files: HepanSoftInvite.swift, HepanSoftInviteSheet.swift, DailyHomeView.swift, MatchHomeView.swift, AppNavigationStore.swift, AnalyticsEvent.swift, AnalyticsService.swift, HepanSoftInviteTests.swift, test_hepan_soft_invite_ns104.py, stories/backlog.json, stories/sync.md
- Notes: Post-value soft sheet after 「今日已讀」; 邀請 → NS-90 invite composer (no Contacts); 稍後 ≥7d quiet + max 2 shows; skip if ≥1 friendship or manual 合盤 visit; analytics hepan_soft_invite_*; Linux smoke 7 green; PR #106.


## NS-105: 合盤 — dual scores as 相處節奏 weather (not fate %)
- Completed: 2026-11-10T16:06:50Z
- Branch: feat/NS-105 → merged to main
- Files: ios/NorthStar/Models/HepanRhythmScore.swift, ios/NorthStar/Views/HepanRhythmScoreView.swift, ios/NorthStar/Models/HepanRelationshipLens.swift, ios/NorthStar/Views/MatchHomeView.swift, ios/NorthStar/Analytics/AnalyticsEvent.swift, ios/NorthStar/Analytics/AnalyticsService.swift, ios/NorthStarTests/HepanRhythmScoreTests.swift, ios/NorthStarTests/AnalyticsTests.swift, backend/tests/test_hepan_rhythm_score_ns105.py, stories/backlog.json, stories/sync.md
- Notes: Dual 八字/紫微 soft weather bars (順暢·留意·可練習); numerics demoted behind 「細節」; no friend ranking by overall; free MVP full dual; analytics hepan_score_view / hepan_score_detail_expand. PR #107. Linux smoke **6** green (+ NS-91/67/104 still green). Synced NS-252–253. Next → NS-106.


## NS-106: Explore — mid-lesson 「接著上次」 one-tap resume
- Completed: 2026-11-11T16:10:17Z
- Branch: feat/NS-106 → merged to main
- Files: ios/NorthStar/Models/ExploreLessonResume.swift, ios/NorthStar/Models/ExploreLanding.swift, ios/NorthStar/Views/ExploreLessonView.swift, ios/NorthStar/Views/ExploreLandingView.swift, ios/NorthStar/Views/ExploreHomeView.swift, ios/NorthStar/Analytics/AnalyticsEvent.swift, ios/NorthStar/Analytics/AnalyticsService.swift, ios/NorthStarTests/ExploreLessonResumeTests.swift, ios/NorthStarTests/AnalyticsTests.swift, ios/NorthStarTests/ExploreLandingTests.swift, backend/tests/test_explore_lesson_resume_ns106.py, stories/backlog.json, stories/sync.md
- Notes: Single in-progress resume cursor (module + step + scroll); Explore prefers 「接著上次」 / 「從頭再看」 / 「不繼續了」; clears on 「學完了」; analytics explore_resume_shown|tap + explore_restart_tap outside coreFunnel. Synced NS-254–255. PR #108.

## NS-107: Explore — in-lesson 「找找你的盤」 guided locate practice
- Completed: 2026-11-12T16:09:55Z
- Branch: feat/NS-107 → merged to main (PR #109)
- Files: ios/NorthStar/Models/ExploreLocatePractice.swift, Views/ExploreLocatePracticeView.swift, ExplorePathModule.swift, ExploreLessonResume.swift, ExploreLessonView.swift, ExploreHomeView.swift, AnalyticsEvent/Service, ExploreLocatePracticeTests.swift, AnalyticsTests.swift, backend/app/content/explore_path/modules.json, backend/tests/test_explore_locate_practice_ns107.py, stories sync/backlog
- Notes: Optional locate schema on NS-68 lessons; mini-chart one highlight + 「找到了」/「先略過」; dual peek ≤60s when 七殺 dual mapping; analytics explore_locate_*; no XP/shame. Linux smoke **8** green (+ NS-68/106 still green). Synced NS-256–257. Next → NS-108.


## NS-109: Onboarding — soft Sign in with Apple after first Daily (try-before-account)
- Completed: 2026-11-14
- Branch: feat/NS-109 → merged to main (PR #111)
- Files: ios/NorthStar/Models/AuthSoftAsk.swift, ios/NorthStar/Views/AuthSoftAskSheet.swift, ios/NorthStar/Views/DailyHomeView.swift, ios/NorthStar/Analytics/AnalyticsEvent.swift, ios/NorthStar/Analytics/AnalyticsService.swift, ios/NorthStarTests/AuthSoftAskTests.swift, ios/NorthStarTests/AnalyticsTests.swift, backend/tests/test_auth_soft_ask_ns109.py, stories/*
- Notes: Soft sheet after 「今日已讀」; 「使用 Apple 登入」 → NS-04; 「稍後」 → appleSoftAskDeferred; skip if signed in; stagger NS-86→109→96/104; analytics auth_soft_ask_*; Synced NS-260–261. Linux smoke **8** green (+ NS-86/104 still green). Notion NS-109 → Done. Next = NS-110.


## NS-110: Retention — widget day-bound freshness & deep-link contract
- Completed: 2026-11-15T16:10:10Z
- Branch: feat/NS-110 → merged to main (PR #112)
- Files: ios/NorthStar/Widgets/WidgetDailyBridge.swift, WidgetDailyPayload/Publisher/DeepLink.swift, DailyGuidanceWidget.swift, AppNavigationStore.swift, NorthStarApp.swift, DailyHomeView.swift, ProfileView.swift, AnalyticsEvent/Service, WidgetDailyTests.swift, AnalyticsTests.swift, backend/tests/test_widget_day_bound_ns110.py (+ NS-62/NS-70 smoke updates), stories/*
- Notes: Day-bound App Group contract; waiting 「今日指引準備中」; midnight timeline + reload after Daily/已讀; deep link day=YYYY-MM-DD; analytics widget_freshness_ok|stale_waiting|tap|deeplink_miss. Linux smoke **9** NS-110 + **20** NS-62 green. Synced NS-262–263. Next → NS-111.

## NS-111: Retention — evening 「今晚已收」 finite wind-down close
- Completed: 2026-11-16T16:10:00Z
- Branch: feat/NS-111 → merged to main
- Files: ios/NorthStar/Models/EveningComplete.swift, Views/EveningCompleteGlanceView.swift, Views/EveningWindDownCard.swift, Views/DailyHomeView.swift, Services/PushCadenceSettings.swift, PushNotificationService.swift, DailyReminderScheduler.swift, NorthStarApp.swift, AnalyticsEvent/Service, EveningCompleteTests.swift, AnalyticsTests.swift, backend/tests/test_evening_complete_ns111.py, stories/*
- Notes: 「今晚已收」 complete via save note or 「收起今晚」; same-night glance; evening notif open/snooze/skip; Pause + daily cap respected; analytics evening_complete|snooze|skip|reopen_glance. Synced NS-264–267. Linux smoke **8** green (+ NS-66 still green). Next → NS-112.


## NS-115: Push — purpose-driven category prefs (晨間 / 晚間) with benefit copy
- Completed: 2026-11-20T16:08:30Z
- Branch: feat/NS-115 → merged to main (PR #117)
- Files: NotificationCategory.swift, ProfileView.swift, DailyReminderScheduler.swift, NotificationSoftAskSheet.swift, DailyHomeView.swift, AnalyticsEvent/Service, EveningSoftEnable.swift, NotificationCategoryTests.swift, NotificationSoftAskTests/EveningWindDownTests/AnalyticsTests updates, test_push_category_prefs_ns115.py, stories sync/backlog
- Notes: Profile 「通知」 lists 「晨間指引」 + 「晚間收束」 with benefit copy; categories independent (morning OFF keeps evening); soft-ask morning-only promise; analytics push_category_toggled; synced NS-272–275. **8** Linux smoke tests green (+ related NS-61/66/86/97/114). Next → NS-116.

## NS-114: Push — auto-cooldown after consecutive ignores (kind pause until return)
- Completed: 2026-11-19T16:09:01Z
- Branch: feat/NS-114 → merged to main (PR #116)
- Files: PushCooldown.swift, DailyReminderScheduler, MorningPushSuppression, AnalyticsEvent/Service, NorthStarApp, DailyHomeView, ProfileView, PushNotificationService, APIClient, PushCooldownTests, push_cadence/dispatch/schemas/api, test_push_cooldown_ns114.py, stories sync/backlog
- Notes: After N=3 consecutive morning ignores (dismiss or delivered+no open), auto `push_cooldown` cancels pending morning + skips remote morning; one calm notice; Profile 「晨間提醒：暫時休息中」 + 「恢復提醒」; exit on daily_open / Profile notifications / master toggle; resume NS-87 once (no backlog); precedence Pause→mute→quiet→already-done→cooldown; evening independent; analytics push_ignore_streak / push_cooldown_entered / push_cooldown_exited. Synced NS-270–271. **12** Linux smoke tests green. Next → NS-115.

## NS-117: Daily — 「兩種天氣」 dual-lens when 八字×紫微 soft-diverge
- Completed: 2026-11-22T16:05:29Z
- Branch: feat/NS-117 → merged to main (PR #119)
- Files: ios/NorthStar/Models/DailySoftDivergence.swift, Views/DailySoftDivergenceView.swift, Services/DailyGuidanceLibrary.swift, Views/DailyHomeView.swift, AnalyticsEvent/Service, DailySoftDivergenceTests.swift, AnalyticsTests.swift, backend/tests/test_daily_soft_divergence_ns117.py, stories sync/backlog
- Notes: Payload-driven soft|none 「兩種天氣」 below Daily lead; two agency lenses + bridge; free readable; ban conflict/FOMO/paywall; analytics daily_divergence_*; synced NS-276–277. Linux smoke **8** green (+ NS-99/102/116 still green). Next → NS-118.


## NS-118: 合盤 — 「今日相處」 day-bound mutual glance (finite social ritual)
- Completed: 2026-11-23T16:10:00Z
- Branch: feat/NS-118 → merged to main (PR #120)
- Files: ios/NorthStar/Models/HepanTodayGlance.swift, Views/HepanTodayGlanceView.swift, Views/MatchHomeView.swift, AnalyticsEvent/Service, HepanTodayGlanceTests.swift, AnalyticsTests.swift, backend/tests/test_hepan_today_glance_ns118.py, stories sync/backlog
- Notes: Day-keyed dual-system lead + tip under NS-91 lens; 「今日已收」 finite close; ≤1 dismissible list 「今日可看」; free full glance; ban FOMO/大凶; analytics hepan_today_*. Synced NS-278–279. Linux smoke **7** NS-118 + related hepan green (**29** total). Next → NS-119.

## NS-119: 合盤 — mutual visibility scope (摘要 default · full 命盤 opt-in)
- Completed: 2026-11-24
- Branch: feat/NS-119 → merged to main (PR #121)
- Files: HepanVisibilityScope.swift; HepanVisibilityScopeView.swift; FriendshipDTOs.swift; MatchHomeView.swift; friendships service/API/schemas; AnalyticsEvent/Service; HepanVisibilityScopeTests.swift; AnalyticsTests; test_hepan_visibility_ns119.py; stories sync/backlog
- Notes: Default post-accept = 合盤摘要; free dual compare without full-chart gate; 「互相可見命盤」 mutual opt-in + pending; chart-peek strips birth fields; revoke without unfriend; analytics hepan_visibility_*; synced NS-280–281. Linux smoke **8** NS-119 + related hepan (**39** friendships suite) green. Next → NS-120.

## NS-120: Explore 「問問你的盤」 conversational chart Q&A (finite, chart-grounded)
- Completed: 2026-11-25T16:13:12Z
- Branch: feat/NS-120 → merged to main (PR #122)
- Files: backend/app/ai/chart_qa.py, api/chart_qa.py, schemas/chart_qa.py, services/chart_qa_rate_limit.py, tests/test_chart_qa_ns120.py; ios ChartQASession/ChartQAPanelView/ChartQADTO; wire ExploreLessonView/InterpretationCardLoader/DailyTermExplainSheet; AnalyticsEvent/Service; ChartQASessionTests; stories sync/backlog
- Notes: Finite max-3-turn chart Q&A with citations; free 1 / premium 5 daily; offline canned fallback; calm 「先消化一下，明天再來」; topic telemetry outside coreFunnel. Linux smoke **15** green (+ NS-44 still green). Synced NS-282–283. Next → NS-121.


## NS-121: Explore post-lesson 「下一個好奇」 adjacent-concept nudge
- Completed: 2026-11-26T16:10:28Z
- Branch: feat/NS-121 → merged to main (PR #123)
- Files: ios/NorthStar/Models/ExploreNextCuriosity.swift, Views/ExploreNextCuriosityView.swift, ExplorePathModule.swift, ExploreLessonView.swift, ExploreHomeView.swift, AnalyticsEvent/Service, ExploreNextCuriosityTests.swift, AnalyticsTests.swift, backend/tests/test_explore_next_curiosity_ns121.py (+ NS-107 home facts wire), stories sync/backlog
- Notes: After 「學完了」, one chart-linked 「下一個好奇」 (命宮/日主/月柱 → next path lesson) or 「明天見」 farewell; 「明天來看看」 bookmarks without auto-start; dismissible; max one/lesson; no XP/streak; analytics explore_curiosity_*; Linux smoke **6** NS-121 (+ NS-106/107) green. Synced NS-284. Next → NS-122.

## NS-122: Onboarding — mid-flow draft resume 「接著排盤」
- Completed: 2026-11-27T16:07:21Z
- Branch: feat/NS-122 → merged to main (PR #124)
- Files: ios/NorthStar/Models/OnboardingDraft.swift, Views/OnboardingDraftResumeView.swift, Views/OnboardingView.swift, AnalyticsEvent/Service, OnboardingDraftTests.swift, AnalyticsTests.swift, backend/tests/test_onboarding_draft_resume_ns122.py, stories sync/backlog
- Notes: On-device draft past Welcome; cold-launch 「接著排盤」 / 「重新開始」; restore fields+step; finish clears draft; no account/OS/Apple/friends on resume; analytics onboarding_draft_* outside coreFunnel. Linux smoke **5** NS-122 (+ NS-22/92/93 → **28**) green. Synced NS-285–287. Next → NS-123.

## NS-123: Onboarding — 「排盤用性別」 why-first + after birth date
- Completed: 2026-11-28T16:05:00Z
- Branch: feat/NS-123 → merged to main (PR #125)
- Files: ios/NorthStar/Models/OnboardingGenderWhy.swift, Views/OnboardingView.swift, Views/BirthDataEditorView.swift, Models/OnboardingDraft.swift, AnalyticsEvent/Service, OnboardingGenderWhyTests.swift, AnalyticsTests.swift, backend/tests/test_onboarding_gender_why_ns123.py (+ NS-22 smoke tweak), stories sync/backlog
- Notes: Birth date before gender; why-first 「排盤用」 framing for 紫微大運起運; female/male only; kind validation; Profile edit shares copy; analytics onboarding_gender_*; Linux smoke **8** NS-123 (+ NS-22/122 → **22**) green. Synced NS-288–289. Next → NS-124.



## NS-125: Retention — widget glance-mode preference (face picker)
- Completed: 2026-11-30
- Branch: feat/NS-125 → merged to main
- PR: https://github.com/Charleschtsoi/North-Star/pull/127
- Files: WidgetGlanceMode.swift, WidgetDailyPayload/Bridge/Publisher.swift, DailyGuidanceWidget.swift, ProfileView.swift, AnalyticsEvent/Service, WidgetGlanceModeTests.swift, WidgetDailyTests.swift, AnalyticsTests.swift, test_widget_glance_mode_ns125.py, stories sync/backlog
- Notes: Profile 「小工具」 three-mode face picker (今日一句 / 日主·命宮 / 已收到優先); App Group glance_mode; Pause wins; deep-link unchanged; analytics widget_glance_mode_set|widget_face_rendered. Linux smoke **7** NS-125 (+ NS-62/110 → **36**) green. Synced NS-292–295. Next → NS-126.


## NS-126: Morning — optional real-world cue stack 「接在…之後」 (habit anchor, not push)
- Completed: 2026-12-01T16:11:21Z
- Branch: feat/NS-126 → merged to main
- PR: https://github.com/Charleschtsoi/North-Star/pull/128
- Files: MorningStackCue.swift, MorningStackCueSheet/Editor.swift, MorningRitualCTA.swift, ChartHomeView.swift, DailyHomeView.swift, ProfileView.swift, AnalyticsEvent/Service, MorningStackCueTests.swift, AnalyticsTests.swift, test_morning_stack_cue_ns126.py, stories sync/backlog
- Notes: Optional cue presets + free-text ≤12; Home 「接在…之後」 line; Settings 晨間儀式; soft sheet after first 「今日已讀」; analytics morning_cue_* without raw free-text; not coupled to push. Linux smoke **5** green. Next → NS-127.

## NS-127: Morning — consecutive-day soft bridge 「昨日已收 · 今日新氣」 (no streak)
- Completed: 2026-12-02T16:03:31Z
- Branch: feat/NS-127 → merged to main
- PR: https://github.com/Charleschtsoi/North-Star/pull/129
- Files: MorningConsecutiveBridge.swift, MorningConsecutiveBridgeView.swift, DailyHomeView.swift, RootView.swift, AnalyticsEvent/Service, MorningConsecutiveBridgeTests.swift, AnalyticsTests.swift, test_morning_consecutive_bridge_ns127.py, stories sync/backlog
- Notes: Soft D1→D2 bridge when yesterday NS-78 complete; exclusive with NS-65/71/98/124; auto-clear ~2s or scroll; analytics morning_consecutive_bridge_shown (no streak length). Synced NS-296–297. Linux smoke **5** green. Next → NS-128.

## NS-128: Push — IANA timezone travel-aware quiet hours + ritual day-key (defer, never 3am)
- Completed: 2026-12-03T16:06:35Z
- Branch: feat/NS-128 → merged to main
- PR: https://github.com/Charleschtsoi/North-Star/pull/130
- Files: UserLocalTime.swift; DailyReminderScheduler; PushNotificationService; PushCadenceSettings; RootView; AnalyticsEvent/Service; UserLocalTimeTests; AnalyticsTests; backend user_local_time.py; push_dispatch; test_push_timezone_ns128.py; stories sync/backlog
- Notes: Persist `timezone_iana` (reject offset-only); quiet hours + ritual clock evaluate in IANA at send/schedule time; quiet-hours after TZ shift **defer** to next open (never fire-through / silent-drop); shared `ritual_local_date` day-key for push↔Daily↔widget; TZ change cancels pending + reschedules once; DST one-send via day-key idempotency; low-confidence TZ conservative defer; analytics push_tz_updated / push_deferred_quiet_hours / push_ritual_day_key. Synced NS-298–301. Linux smoke **12** green. Next → NS-129.


## NS-130: Daily — 「今天我關心」 day-bound user focus lens (agency domain pick)
- Completed: 2026-12-05T16:05:41Z
- Branch: feat/NS-130 → merged to main
- PR: https://github.com/Charleschtsoi/North-Star/pull/132
- Files: ios/NorthStar/Models/DailyFocusLens.swift, Views/DailyFocusLensPicker.swift, Models/DailyWeatherScore.swift, Models/DailyAgencyOption.swift, Views/DailyHomeView.swift, AnalyticsEvent/Service, DailyFocusLensTests.swift, AnalyticsTests.swift, backend/tests/test_daily_focus_lens_ns130.py, stories sync/backlog
- Notes: Day-keyed 「今天我關心」 chips near weather; domains = 事業/感情/體力/心情; default NS-88 engine focus; override re-emphasizes meter + free readable + optional 宜忌 soft reorder; never rewrites 「今日一句」; analytics daily_focus_lens_shown|changed + daily_focus_lens_domain. Linux smoke **8** NS-130 (+ NS-88/117 → **25**) green. Synced NS-302–303. Next → NS-131.

## NS-131: Daily — Stories share composition 「只帶一句」 meter-off default (NS-46 ethics)
- Completed: 2026-12-06T16:07:52Z
- Branch: feat/NS-131 → merged to main
- PR: https://github.com/Charleschtsoi/North-Star/pull/133
- Files: DailyShareComposition.swift; ShareCardService/Preview/DTO; DailyHomeView weather toggle; DailySoftShare handoff; AnalyticsEvent/Service; share_card.py + schemas/api; DailyShareCompositionTests; test_daily_share_composition_ns131.py; stories sync/backlog
- Notes: Sentence-first Stories PNG (identity + 「今日一句」); meters/忌 hidden by default; optional 「附上今日氣象」 ≤1 agency band (NS-130 lens); ban list; analytics daily_stories_share_render|meter_opt_in. Linux smoke **11** NS-131 (+ NS-46/103 → **37**) green. Synced NS-304–305. Next → NS-132.

## NS-132: 合盤 — invitee 「收到合盤邀請」 calm land → personal wow → informed accept
- Completed: 2026-12-07T16:04:11Z
- Branch: feat/NS-132 → merged to main
- Files: ios/NorthStar/Models/HepanInviteeLand.swift, ios/NorthStar/Views/HepanInviteeLandView.swift, ios/NorthStar/Navigation/AppNavigationStore.swift, ios/NorthStar/Views/MatchHomeView.swift, ios/NorthStar/Analytics/AnalyticsEvent.swift, ios/NorthStar/Analytics/AnalyticsService.swift, ios/NorthStarTests/HepanInviteeLandTests.swift, backend/tests/test_hepan_invitee_land_ns132.py, stories/*
- Notes: Deep link/QR/paste opens invitee land (友情 intent + inviter); chart wow (日主·命宮); 「接受後會怎樣」 summary/full/revoke; NS-90 accept; no Contacts/Notification mid-flow; free first friendship no SoftPaywall; analytics hepan_invitee_*. Synced NS-306–307. Linux smoke **7** NS-132 (+ related hepan → **39**) green. PR #134. Next → NS-133.

## NS-133: 合盤 — 「何以如此」 dual provenance for 相處節奏 (八字×紫微 why)
- Completed: 2026-12-08T16:07:30Z
- Branch: feat/NS-133 → merged to main
- PR: https://github.com/Charleschtsoi/North-Star/pull/135
- Files: HepanWhyProvenance.swift; HepanWhyProvenanceView.swift; MatchHomeView.swift; AnalyticsEvent/Service; HepanWhyProvenanceTests.swift; AnalyticsTests.swift; test_hepan_why_provenance_ns133.py; stories sync/backlog
- Notes: Finite 「何以如此」 sheet near weather/today glance; dual 八字+紫微 bullets or soft-diverge; agency tip under lens; free MVP; NS-119 summary scope; self-only chart hop; analytics hepan_why_*. Linux smoke **7** NS-133 (+ related hepan/provenance → **27**) green. Synced NS-308–309. Next → NS-134.

## NS-134: Explore — 「白話先 · 想學再說」 progressive jargon disclosure
- Completed: 2026-12-09
- Branch: feat/NS-134 → merged to main
- Files: ios/NorthStar/Models/ProgressiveExplain.swift, Views/ProgressiveExplainCard.swift, DailyTermExplainSheet.swift, GlossaryAcademyView.swift, InterpretationCardLoader.swift; AnalyticsEvent/Service; ProgressiveExplainTests.swift; backend/tests/test_progressive_explain_ns134.py; stories sync/backlog
- Notes: Shared ExplainCard — 白話 ≤80 words first; in-place 「想學再說」 術語 + mechanic; 「在你的盤」 or glossary/NS-68 fallback; session DepthPreference (cold open = 白話); dual-system separate 八字/紫微 expands; analytics explain_expand|time_on_card|return_explore_24h. Synced NS-310/311. Linux smoke **8** NS-134 (+ related → **71**) green. Next → NS-135.

## NS-135: Explore — 「溫故」 soft resurfacing when a learned term reappears
- Completed: 2026-12-10
- Branch: feat/NS-135 → merged to main
- PR: https://github.com/Charleschtsoi/North-Star/pull/137
- Files: WenGuResurface.swift; WenGuResurfaceView.swift; DailyHomeView; ExploreHome/Lesson; DailyTermExplainSheet; GlossaryAcademyView; InterpretationCardLoader; AnalyticsEvent/Service; WenGuResurfaceTests; AnalyticsTests; test_wengu_resurface_ns135.py; stories sync/backlog
- Notes: LearnedTermStore from NS-68/95/134/107; ≤1 day-bound 「溫故 · 你學過」 under 今日一句; finite sheet 白話≤60 + 「再看術語」 + 「先回到今日」; mute 「先不用提醒」; analytics wengu_shown|open|return_daily. Synced NS-312/313. Linux smoke **7** NS-135 (+ related → **28**) green. Next → NS-136.


## NS-136: Onboarding — dual-core first-wow 「兩種視角」 beat (八字節奏 · 紫微領域)
- Completed: 2026-12-11
- Branch: feat/NS-136 → merged to main
- PR: https://github.com/Charleschtsoi/North-Star/pull/138
- Files: OnboardingDualLens.swift; OnboardingDualLensView.swift; OnboardingView.swift; AnalyticsEvent/Service; OnboardingDualLensTests.swift; AnalyticsTests; OnboardingClimaxTests; test_onboarding_dual_lens_ns136.py; test_onboarding_ns22/ns92; stories sync/backlog
- Notes: Finite post-reveal 「兩種視角」 before NS-92; 八字=時間節奏 / 紫微=人生領域; optional peeks; primary 「看看今日指引」; analytics onboarding_dual_lens_*; totalSteps 10. Linux smoke **6** NS-136 (+ NS-22/92/24 → **31**) green. Synced NS-314–315. Next → NS-137.


## NS-137: Onboarding — birth place 「為何要出生地」 why-first + searchable city (no forced GPS)
- Completed: 2026-12-12T16:04:23Z
- Branch: feat/NS-137 → merged to main
- PR: https://github.com/Charleschtsoi/North-Star/pull/139
- Files: OnboardingCityWhy; BirthPlacePrecision; BirthCity unknown/nearest; CitySearchField; OnboardingView city step; OnboardingDraft/LocalUserProfile placePrecision; BirthDataEditorView; Analytics; Info.plist location usage; OnboardingCityWhyTests; test_onboarding_city_why_ns137.py; stories sync/backlog
- Notes: Why-first 真太陽時 copy; offline searchable curated cities; optional GPS secondary (denial never blocks); skip honesty + placePrecision; reminders interest moved off city step; analytics onboarding_city_*. Linux smoke **9** NS-137 (+ NS-22/93/136 → **32**) green. Synced NS-316–317. Next → NS-138.

## NS-138: Retention — interactive widget 「今日已收」 App Intent (finite, no open)
- Completed: 2026-12-13T16:06:53Z
- Branch: feat/NS-138 → merged to main
- PR: https://github.com/Charleschtsoi/North-Star/pull/140
- Files: WidgetMarkReceived.swift; MarkDailyReceivedIntent.swift; DailyGuidanceWidget.swift; MorningRitualComplete.swift; WidgetDailyPayload.swift; AnalyticsEvent/Service; RootView.swift; WidgetMarkReceivedTests.swift; AnalyticsTests.swift; test_widget_mark_received_ns138.py; stories sync/backlog
- Notes: Medium widget AppIntent marks day-bound received via App Group (same SoT as NS-78); openAppWhenRun=false; finite done face; analytics widget_mark_received*; no streak/paywall. Linux smoke **8** NS-138 (+ related widget → **44**) green. Synced NS-318–319. Next → NS-139.

## NS-139: Retention — mid-quiet 「今天就好」 return (≈7–13 days, no catch-up homework)
- Completed: 2026-12-14T16:07:25Z
- Branch: feat/NS-139 → merged to main
- PR: https://github.com/Charleschtsoi/North-Star/pull/141
- Files: ReentryPolicy.swift; MidQuietReentry.swift; MidQuietReentrySheet.swift; RootView.swift; MorningConsecutiveBridge.swift; AnalyticsEvent/Service; MidQuietReentryTests.swift; AnalyticsTests/LongGapReentryTests updates; test_mid_quiet_reentry_ns139.py; stories sync/backlog
- Notes: Mid-quiet band default [7,13] between NS-65 catch-up and NS-71 long-gap; one-shot welcome without left-N-days; Pause (NS-124) wins; analytics mid_quiet_reentry_*; synced NS-320–323. Linux smoke **7** NS-139 (+ neighbors → **28**) green. Next → NS-140.


## NS-140: Morning — 「昨夜所念」 optional evening→morning anticipation handoff
- Completed: 2026-12-15T16:30:00Z
- Branch: feat/NS-140 → merged to main
- PR: https://github.com/Charleschtsoi/North-Star/pull/142
- Files: MorningSeed.swift; MorningSeedBanner/Sheet/Editor; EveningWindDownCard; DailyHomeView; ProfileView; AnalyticsEvent/Service; MorningSeedTests; AnalyticsTests; test_morning_seed_ns140.py; stories sync/backlog
- Notes: Optional ≤40字/≤80EN seed via evening card or post-NS-78 soft sheet; one-shot morning 「昨夜所念」 banner; Settings clear; analytics length-bucket only. Linux smoke **9** NS-140 (+ NS-66/111 → **23**) green. Next → NS-141.


## NS-141: Morning — 「醒神漸顯」 half-awake staged first-open
- Completed: 2026-12-16T16:05:51Z
- Branch: feat/NS-141 → merged to main
- PR: https://github.com/Charleschtsoi/North-Star/pull/143
- Files: MorningRevealCoordinator.swift; MorningRevealSettingsToggle.swift; DailyHomeView.swift; MorningLeadView.swift; ProfileView.swift; AnalyticsEvent/Service; MorningRevealCoordinatorTests.swift; AnalyticsTests.swift; test_morning_reveal_ns141.py; stories sync/backlog
- Notes: Stage A on first unread morning open (05:00–10:59); Stage B via 「展開今日」 or ~50% scroll; Settings 「醒神漸顯」 default ON; analytics morning_staged_*; completed day keeps NS-98 glance. Linux smoke **7** NS-141 (+ NS-140 → **16**) green. Synced NS-324–325. Next → NS-142.

## NS-143: Push — 「稍後再看」 snooze to next calm window (agency defer, not mute guilt)
- Completed: 2026-12-18T16:30:00Z
- Branch: feat/NS-143 → merged to main
- PR: https://github.com/Charleschtsoi/North-Star/pull/145
- Files: MorningSnooze.swift; MorningSnoozeBanner.swift; PushCadenceSettings; PushNotificationService; DailyReminderScheduler.snoozeMorningOnce; NorthStarApp; DailyHomeView; ProfileView; AnalyticsEvent/Service; morning_snooze.py; MorningSnoozeTests; test_morning_snooze_ns143.py; stories sync/backlog
- Notes: One snooze/ritual day to max(now+offset, quietHoursEnd, ritualClock); hide when 「今日已讀」; Passive + NS-101 on re-fire; analytics push_snooze_*; Settings note. Linux smoke **8** NS-143 (+ NS-142/111 → **26**) green. Synced NS-328–331. Next → NS-144.

## NS-144: Daily — 「難日天氣」 hard-day composition (useful friction, never cruelty)
- Completed: 2026-12-19
- Branch: feat/NS-144 → merged to main
- PR: https://github.com/Charleschtsoi/North-Star/pull/146
- Files: HardDaySignal.swift; HardDayCompositionView.swift; DailyHomeView.swift; DailyWeatherScoreStrip.swift; AnalyticsEvent/Service; HardDaySignalTests.swift; AnalyticsTests; hard_day.py; approved_daily_lines.json; test_hard_day_ns144.py; stories sync/backlog
- Notes: HardDaySignal (≥2 low-band meters or primary 忌); calm 「難日天氣」 + lead + 「可選」 move; muted NS-88 chrome; 忌 via NS-89 「緩一緩」; free readable; ≥5 hard/soft fixtures; moderation rejects cruelty; analytics daily_hard_day_*. Linux smoke **11** NS-144 green. Next → NS-145.

## NS-145: Daily — 「這句留下」 private bookmark of 今日一句 (same-day return)
- Completed: 2026-12-20T16:08:18Z
- Branch: feat/NS-145 → merged to main
- PR: https://github.com/Charleschtsoi/North-Star/pull/147
- Files: DailyLineBookmark.swift; DailyLineBookmarkControl.swift; SameDayReopenGlanceView; EveningWindDownCard; DailyHomeView; AnalyticsEvent/Service; DailyLineBookmarkTests; AnalyticsTests; test_daily_line_bookmark_ns145.py; stories sync/backlog
- Notes: Day-keyed private keep of 「今日一句」; 「這句留下」/「已留下」 near lead; NS-98 glance 「你留下的一句」 once; optional evening context ≠ NS-140 seed; free; no share/合盤/FOMO; analytics daily_line_bookmark_*. Linux smoke **8** NS-145 (+ related → **35**) green. Synced NS-332–335. Next → NS-146.

## NS-146: 合盤 — 「解除合盤」 soft revoke / unfriend (agency exit, no guilt)
- Completed: 2026-12-21
- Branch: feat/NS-146 → merged to main
- Files: backend/app/api/friendships.py, backend/app/services/friendships.py, backend/tests/test_hepan_revoke_ns146.py, ios/NorthStar/Models/HepanRevoke.swift, ios/NorthStar/Views/HepanRevokeConfirmSheet.swift, ios/NorthStar/Views/MatchHomeView.swift, ios/NorthStar/Networking/APIClient.swift, AnalyticsEvent/Service, HepanRevokeTests, HepanInviteTests, AnalyticsTests, test_hepan_invite_ns90.py
- Notes: Idempotent DELETE/POST /friends/{id}/revoke; friend-detail confirm sheet (equal-weight Cancel/Confirm, effect list, optional mute off by default); clear peer caches + 「已解除」 toast; analytics hepan_revoke_opened|confirmed (no PII); free exit. Linux smoke **11** NS-146 (+ related hepan → **50**) green. Synced NS-336–337. Next → NS-147.

## NS-147: 合盤 — 「難處天氣」 friction composition (useful friction, never doom / fate %)
- Completed: 2026-12-22T16:06:03Z
- Branch: feat/NS-147 → merged to main
- PR: https://github.com/Charleschtsoi/North-Star/pull/149
- Files: HepanFrictionSignal.swift; HepanFrictionCompositionView.swift; HepanRhythmScoreView; MatchHomeView; AnalyticsEvent/Service; HepanFrictionSignalTests; AnalyticsTests; hepan_friction.py; test_hepan_friction_ns147.py; stories sync/backlog
- Notes: HepanFrictionSignal (≥2 low rhythm meters or practice-band 沖/刑 proxy); calm 「難處天氣」 + lead + 「可選」 care move; muted NS-105 meters; ban 不合/注定分手/soulmate %; lens-aware; 「何以如此」+NS-67 remain; birth/忌 hidden; free readable; analytics hepan_friction_*. Linux smoke **10** NS-147 (+ related → **27**) green. Synced NS-338–339. Next → NS-148.


## NS-148: Explore — 「同一件事 · 兩種說法」 dual-system life-theme bridge
- Completed: 2026-12-23T16:10:31Z
- Branch: feat/NS-148 → merged to main
- PR: https://github.com/Charleschtsoi/North-Star/pull/150
- Files: DualThemeBridge.swift; DualThemeBridgeView.swift; ExploreHomeView; ChartExploreHandoffStore.prepareChartReturn; AnalyticsEvent/Service; DualThemeBridgeTests; AnalyticsTests; test_dual_theme_bridge_ns148.py; stories sync/backlog
- Notes: Finite 4 theme cards (事業/財運/感情/身心); 白話 dual panels ≤60 words; 「想學再說」 natal-tied 術語 (NS-134); primary 「在你的盤上看看」 NS-69 handoff; secondary Daily; post-close optional nudge; analytics explore_bridge_*; ban ranking/FOMO/不合注定. Linux smoke **7** NS-148 (+ related Explore → **22**) green. Synced NS-340–341. Next → NS-149.



## NS-149: Explore — 「這一頁夠了」 finite micro-lesson close
- Completed: 2026-12-24T16:03:08Z
- Branch: feat/NS-149 → merged to main
- PR: https://github.com/Charleschtsoi/North-Star/pull/151
- Files: ExploreSessionClose.swift; ExploreSessionFooter.swift; DailyTermExplainSheet; GlossaryAcademyView; DualThemeBridgeView; ExploreLessonView; ExploreHomeView; DailyTermChip; DualThemeBridge SoftCopy; AnalyticsEvent/Service; ExploreSessionCloseTests; AnalyticsTests; test_explore_session_close_ns149.py; stories sync/backlog
- Notes: Shared primary 「這一頁夠了」 on glossary / Daily term / bridge / lesson; entry-context return; mid-path NS-106 resume; optional nudge accept telemetry; no XP/FOMO. Linux smoke **6** NS-149 (+ related Explore → **52**) green. Synced — no new Notion stories beyond NS-341. Next → NS-150.

## NS-150: Onboarding — 「排盤中」 dual-engine anticipation wait (水墨 staged compute)
- Completed: 2026-12-25T16:30:00Z
- Branch: feat/NS-150 → merged to main
- Files: OnboardingChartBuilding.swift; OnboardingChartBuildingView.swift; OnboardingView.swift; AnalyticsEvent/Service; OnboardingChartBuildingTests.swift; AnalyticsTests; test_onboarding_chart_building_ns150.py; test_onboarding_ns22/dual_lens step bumps; stories sync/backlog
- Notes: Dedicated 「排盤中」 wait between birth confirm and NS-24 reveal; max 4 staged beats; exit on engine/API ready (never fixed timer); ambient 「還在為你排盤」 + soft retry; city personalization only; no OS/paywall; Reduce Motion + VoiceOver; analytics onboarding_chart_building_*. Linux smoke **10** NS-150 (+ neighbors → **41**) green. Synced NS-342–343. Next → NS-151.

## NS-151: Onboarding — 西曆/農曆 「為何要選曆法」 why-first + 閏月 honesty
- Completed: 2026-12-26T16:09:16Z
- Branch: feat/NS-151 → merged to main
- Files: OnboardingCalendarWhy.swift; LunarCalendarTable.swift; lunar_calendar_1900_2100.json; OnboardingView.swift; AnalyticsEvent/Service; OnboardingCalendarWhyTests.swift; AnalyticsTests; test_onboarding_calendar_why_ns151.py; stories sync/backlog/ideas
- Notes: Why-first 曆法 step; leap-aware month list stores is_leap; soft 立春 「了解更多」; honest 西曆↔農曆 remap confirm; no GPS/notif/account gate; analytics onboarding_calendar_system_selected|leap_month_used|lichun_note_expanded. Linux smoke **10** NS-151 (+ neighbors/lunar → **91**) green. Synced NS-344–347. Next → NS-152.

## NS-152: Retention — 「節氣新氣」 solar-term soft re-invite (calendar milestone, quiet users)
- Completed: 2026-12-27T16:30:00Z
- Branch: feat/NS-152 → merged to main
- PR: https://github.com/Charleschtsoi/North-Star/pull/152
- Files: solar_terms.py (current_solar_term / new_solar_term_since); jieqi_reinvite.py; JieQiCalendar.currentSolarTerm; JieQiReinvite + Sheet; RootView prefer-over-gap; DailyReminderScheduler Passive push; NorthStarApp open; AnalyticsEvent/Service; JieQiReinviteTests; test_jieqi_reinvite_ns152.py; stories sync/backlog
- Notes: Quiet ≥7 + 節氣 crossed → one soft invite/term; Pause excluded; no morning-nudge stack; 「{節氣}到了 · 今日新氣」 → Daily; analytics jieqi_reinvite_*. Linux smoke **13** NS-152 (+ neighbors/solar → **55**) green. Synced NS-348–349. Next → NS-153.

## NS-153: Retention — 「先安靜一陣子」 re-activation quiet exit (after ignored kind outbound)
- Completed: 2026-12-28T16:07:50Z
- Branch: feat/NS-153 → merged to main
- PR: https://github.com/Charleschtsoi/North-Star/pull/153
- Files: ReactivationQuiet.swift; jieqi gate; DailyReminderScheduler cancel; NorthStarApp/Root/Daily/Profile wire; Analytics; API /push/reactivation-quiet; reactivation_quiet.py; ReactivationQuietTests; test_reactivation_quiet_ns153.py; stories sync/backlog
- Notes: M=2 ignored reactivation touches → quiet; 48h ignore window; cancel 節氣 only; no urgency escalation; exit on daily_open; NS-114 independent; analytics reactivation_*. Linux smoke **13** NS-153 (+ neighbors → **38**) green. Next → NS-154.

## NS-154: Morning — 「今天先到這」 Stage-A-sufficient early close (low-capacity mornings)
- Completed: 2026-12-29T16:03:31Z
- Branch: feat/NS-154 → merged to main
- PR: https://github.com/Charleschtsoi/North-Star/pull/154
- Files: MorningEarlyClose.swift; MorningRevealCoordinator; DailyHomeView Stage A cluster; MorningLeadView showsMarkDone; AnalyticsEvent/Service; MorningEarlyCloseTests; AnalyticsTests; test_morning_early_close_ns154.py; stories sync/backlog
- Notes: Stage A primary 「今天先到這」 writes same NS-78 morning_ritual_complete day-key; 「展開今日」 secondary; expand-after-close keeps complete + morning_early_close_then_expand; staging OFF keeps 「今日已讀」; agency bans; duration_sec logged. Linux smoke **7** NS-154 (+ NS-141 → **14**) green. Synced NS-350–351. Next → NS-155.

## NS-155: Morning — 「接著剛才」 same-morning mid-ritual resume (life interrupt)
- Completed: 2026-12-30T16:10:00Z
- Branch: feat/NS-155 → merged to main
- PR: https://github.com/Charleschtsoi/North-Star/pull/155
- Files: MorningMidResume.swift; MorningMidResumeChip.swift; MorningRevealCoordinator; DailyHomeView; AnalyticsEvent/Service; MorningMidResumeTests; AnalyticsTests; test_morning_mid_resume_ns155.py; stories sync/backlog
- Notes: Persist ritual_phase/scroll per day-key; Stage B resume + soft 「接著剛才」 chip (≤4s); Stage A-only stays Stage A without settle replay; complete → NS-98; day rollover clears; analytics morning_mid_resume*. Linux smoke **8** NS-155 (+ NS-154/141 → **22**) green. Synced NS-352–353. Next → NS-156.

## NS-156: Push — post-Allow 「就這樣提醒你」 expectation confirm + first send waits for ritual
- Completed: 2026-12-31T16:15:00Z
- Branch: feat/NS-156 → merged to main
- PR: https://github.com/Charleschtsoi/North-Star/pull/156
- Files: PostAllowConfirm.swift; NotificationPostAllowConfirmSheet.swift; DailyReminderScheduler; DailyHomeView; ProfileView; PushNotificationService; APIClient; AnalyticsEvent/Service; push schemas/api/cadence/dispatch; NotificationPostAllowConfirmTests; AnalyticsTests; test_push_post_allow_ns156.py; stories sync/backlog
- Notes: Once-per-install post-Allow confirm (知道了 / 調整提醒 / 先不要); stamp firstGuidanceEligibleAt so first guidance waits for next ritual (07:05+07:00→tomorrow); remote may_send_slot before_first_guidance; analytics push_post_allow_confirm_*. Linux smoke **14** NS-156 (+ NS-86 → **23**) green; neighbor cadence **57** green. Synced NS-354–357. Next → NS-157.

## NS-157: Push — 「語氣守門」 lock-screen tone lint (agency, never cruelty / judgment)
- Completed: 2027-01-01T16:45:00Z
- Branch: feat/NS-157 → merged to main
- PR: https://github.com/Charleschtsoi/North-Star/pull/157
- Files: push_tone_lint.py; push_payload.py; PushToneLint.swift; PushPayloadBuilder.swift; DailyGuidanceLibrary.swift; DailyReminderScheduler.swift; AnalyticsEvent/Service; PushToneLintTests.swift; AnalyticsTests.swift; test_push_tone_lint_ns157.py; stories sync/backlog
- Notes: Shared tone gate (insult/shame/relationship/doom/casino + NS-101 marketing); rewrite once grounded in chart facts else dated NS-61 fallback; APNs + local; analytics push_tone_lint_*; ≥15 pass / ≥10 fail fixtures; NS-144 hard-day stays in-app; Passive interruption unchanged. Linux smoke **49** NS-157 (+ NS-101/142 → **79**) green. Next → NS-158.



## NS-158: Daily — 「今日落實」 pick one 可選 as soft day carry (insight→practice)
- Completed: 2027-01-02T16:08:41Z
- Branch: feat/NS-158 → merged to main
- PR: https://github.com/Charleschtsoi/North-Star/pull/158
- Files: DailyCarry.swift; DailyCarryControl.swift; DailyAgencyOptionsView; DailyHomeView; SameDayReopenGlanceView; AnalyticsEvent/Service; DailyCarryTests; AnalyticsTests; test_daily_carry_ns158.py; stories sync/backlog
- Notes: Cap-1 day-keyed soft carry on 「可選」 only (never 緩一緩); invitation copy 「今天可以試試」; 「先不帶」 clear; mid-day + NS-98 glance; hard-day optional move wire-in; analytics daily_carry_*; free tier. Linux smoke **6** NS-158 (+ neighbors → **48**) green. Synced NS-358–359. Next → NS-159.
