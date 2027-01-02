## 2027-01-01T16:20:00Z — Daily sync (NS-157 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-157](https://app.notion.com/p/3e37161f126181b5b80aef8f41d4f1dc) + [Stories DB](collection://3ab7161f-1261-8003-ab0f-000bb8f0ac2c)
- **Notion last edited (spec page):** 2026-08-10T07:49:09.840Z (unchanged vs backlog)
- **NS-157 page last edited:** 2026-09-22T16:10:53.336Z
- **NS-157 AC vs backlog:** match Notion — `PushToneLint` ban classes (insult / shame / relationship sabotage / medical-financial / doom / casino); §4.2 allowlist; lint fail → 1 grounded rewrite else dated NS-61 fallback; APNs + local; ≥15 pass / ≥10 fail fixtures; analytics `push_tone_lint_fail` (+ rewrite/fallback/alert); regress NS-101 + NS-142 Passive
- **Dependencies:** NS-34 ✅, NS-40 ✅, NS-61 ✅, NS-75 ✅, NS-101 ✅, NS-51 ✅, NS-50 ✅
- **New stories in Notion not in backlog:** none (Stories DB max Name NS-357 already synced 2026-12-31)
- **Current story:** NS-157
- **Notion status:** NS-157 → In progress
- **Inferred files:** push_tone_lint.py; push_payload.py wire; PushToneLint.swift; PushPayloadBuilder / DailyGuidanceLibrary / DailyReminderScheduler; Analytics; XCTest + Linux smoke

## 2026-12-31T16:10:00Z — Daily sync (NS-156 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-156](https://app.notion.com/p/3e37161f126181be80b5f7e4c216461d) + [Stories DB](collection://3ab7161f-1261-8003-ab0f-000bb8f0ac2c)
- **Notion last edited (spec page):** 2026-08-10T07:49:09.840Z (unchanged vs backlog)
- **NS-156 page last edited:** 2026-09-22T16:10:53.336Z
- **NS-156 AC vs backlog:** match Notion — post-Allow ≤1 「就這樣提醒你」 confirm; 繁中 benefit 晨間今日指引 + ritual window; CTAs 知道了 / 調整提醒 / 先不要; no immediate welcome push; first send = next ritual day-key (07:05 grant + 07:00 ritual → tomorrow); analytics push_post_allow_confirm_*; soft-ask / denied regression
- **Dependencies:** NS-34 ✅, NS-61 ✅, NS-86 ✅, NS-87 ✅, NS-100 ✅, NS-115 ✅, NS-128 ✅, NS-129 ✅, NS-50 ✅
- **New stories in Notion not in backlog:** **NS-354**, **NS-355** (2026-12-30), **NS-356**, **NS-357** (2026-12-31) appended
- **Current story:** NS-156
- **Notion status:** NS-156 → In progress
- **Inferred files:** PostAllowConfirm; NotificationPostAllowConfirmSheet; DailyReminderScheduler clamp; DailyHomeView / ProfileView wire; Analytics; push prefs `first_guidance_eligible_at`; may_send_slot gate; XCTest + Linux smoke

## 2026-12-29T16:05:00Z — Daily sync (NS-154 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-154](https://app.notion.com/p/3e27161f1261819fa5eddebcb8b7e81f) + [Stories DB](collection://3ab7161f-1261-8003-ab0f-000bb8f0ac2c)
- **Notion last edited (spec page):** 2026-08-10T07:49:09.840Z (unchanged vs backlog)
- **NS-154 page last edited:** 2026-09-21T16:04:50.354Z
- **NS-154 AC vs backlog:** match Notion — Stage A primary 「今天先到這」; same morning_ritual_complete day-key as NS-78; Stage B not required; expand-after-close keeps complete; staging OFF collapses to 「今日已讀」; agency bans; analytics morning_early_close / morning_early_close_then_expand + duration_sec; offline day-key
- **Dependencies:** NS-78 ✅, NS-141 ✅, NS-99 ✅, NS-63 ✅
- **New stories in Notion not in backlog:** **NS-350**, **NS-351** appended (Stories DB Name NS-350/NS-351; Story ID column offset +1)
- **Current story:** NS-154
- **Notion status:** NS-154 → In progress
- **Inferred files:** MorningEarlyClose; MorningRevealCoordinator copy; DailyHomeView Stage A CTA cluster; MorningLeadView hide mark-done on Stage A; Analytics; XCTest + Linux smoke

## 2026-12-28T16:10:00Z — Daily sync (NS-153 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-153](https://app.notion.com/p/3e17161f12618140967bc5b51759e10f) + [Stories DB](collection://3ab7161f-1261-8003-ab0f-000bb8f0ac2c)
- **Notion last edited (spec page):** 2026-08-10T07:49:09.840Z (unchanged vs backlog)
- **NS-153 page last edited:** 2026-09-20T16:02:45.369Z
- **NS-153 AC vs backlog:** refreshed to match Notion — reactivation_touch types; M=2 → quiet; 48h ignore window; cancel reactivation only; precedence Pause→mute→quiet→節氣→NS-114; calm notice; analytics reactivation_*; no NS-114 swallow
- **Dependencies:** NS-152 ✅, NS-114 ✅, NS-61 ✅, NS-50 ✅
- **New stories in Notion not in backlog:** none (Stories DB max Name NS-349 / Story ID 350)
- **Current story:** NS-153
- **Notion status:** NS-153 → In progress
- **Inferred files:** ReactivationQuiet; jieqi gate; scheduler cancel; Root/Daily/Profile wire; Analytics; API /push/reactivation-quiet; XCTest + Linux smoke

## 2026-12-27T16:05:00Z — Daily sync (NS-152 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-152](https://app.notion.com/p/3e17161f1261814fbe6cfbbdb3a33260) + [Stories DB](collection://3ab7161f-1261-8003-ab0f-000bb8f0ac2c)
- **Notion last edited (spec page):** 2026-08-10T07:49:09.840Z (unchanged vs backlog)
- **NS-152 page last edited:** 2026-09-20T16:02:45.369Z
- **NS-152 AC vs backlog:** refreshed to match Notion — `newSolarTermSinceLastOpen` via NS-06 + last `daily_open`; quiet ≥7 + 節氣 crossed; Pause excluded; ≤1 invite/term; no morning-nudge stack; in-app 「{節氣}到了 · 今日新氣」 → Daily; Passive push + 今日一句 + deep-link; copy bans; prefer over mid/long gap; analytics `jieqi_reinvite_*`
- **Dependencies:** NS-06 ✅, NS-32 ✅ (soft: NS-61/70/101/110/114/128/142/65/139/71)
- **New stories in Notion not in backlog:** **NS-348**, **NS-349** appended (Stories DB Name NS-348/NS-349; Story ID column offset +1)
- **Current story:** NS-152
- **Notion status:** NS-152 → In progress
- **Inferred files:** solar_terms helpers; jieqi_reinvite service; JieQiCalendar currentSolarTerm; JieQiReinvite + Sheet; RootView prefer; DailyReminderScheduler Passive push; Analytics; XCTest + Linux smoke

---
## 2026-12-26T16:05:00Z — Daily sync (NS-151 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-151](https://app.notion.com/p/3e07161f1261818a95c8c332c1facf9b) + [Stories DB](collection://3ab7161f-1261-8003-ab0f-000bb8f0ac2c)
- **Notion last edited (spec page):** 2026-08-10T07:49:09.840Z (unchanged vs backlog)
- **NS-151 page last edited:** 2026-09-19T16:04:05.826Z
- **NS-151 AC vs backlog:** match Notion — why-first 西曆|農曆; 閏月 marked in month list + leap flag in payload; soft 立春 note + 「了解更多」; engine lunar(+leap)→civil; honest remap confirm; no GPS/notif/account gate; analytics `onboarding_calendar_system_selected` / `onboarding_leap_month_used` / `onboarding_lichun_note_expanded`; QA leap + 立春 fixtures + VoiceOver
- **Dependencies:** NS-22 ✅ (soft: calendar APIs, NS-122, NS-108, NS-50)
- **New stories in Notion not in backlog:** **NS-344**, **NS-345** (from 2026-12-25), **NS-346**, **NS-347** (from 2026-12-26) appended
- **Current story:** NS-151
- **Notion status:** NS-151 → In progress
- **Inferred files:** OnboardingCalendarWhy; LunarCalendarTable + JSON pack; OnboardingView birthDateStep; AnalyticsEvent/Service; XCTest + Linux smoke

---
## 2026-12-25T16:05:00Z — Daily sync (NS-150 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-150](https://app.notion.com/p/3e07161f12618161b165e8b5ad9497c2) + [Stories DB](collection://3ab7161f-1261-8003-ab0f-000bb8f0ac2c)
- **Notion last edited (spec page):** 2026-08-10T07:49:09.840Z (unchanged vs backlog)
- **NS-150 page last edited:** 2026-09-19T16:04:05.826Z
- **NS-150 AC vs backlog:** match Notion — dedicated `OnboardingChartBuildingView`; max 4 staged beats; exit on engine/API ready (never fixed timer); slow-path ambient 「還在為你排盤」 + soft retry; light city personalization only; no OS/Apple/friends/paywall; Reduce Motion + VoiceOver; analytics `onboarding_chart_building_shown|ready_ms|failed`
- **Dependencies:** NS-22 ✅, NS-24 ✅, NS-20 ✅ (soft: NS-23, NS-136, NS-92, NS-50)
- **New stories in Notion not in backlog:** **NS-342**, **NS-343** appended (Stories DB Name NS-342/NS-343; Story ID column offset +1)
- **Current story:** NS-150
- **Notion status:** NS-150 → In progress
- **Inferred files:** OnboardingChartBuilding (+Controller); OnboardingChartBuildingView; OnboardingView step insert; Analytics; XCTest + Linux smoke

---
## 2026-12-24T16:05:00Z — Daily sync (NS-149 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-149](https://app.notion.com/p/3df7161f12618101ba85ff32aee5dd4d) + [Stories DB](collection://3ab7161f-1261-8003-ab0f-000bb8f0ac2c)
- **Notion last edited (spec page):** 2026-08-10T07:49:09.840Z (unchanged vs backlog)
- **NS-149 page last edited:** 2026-09-18T16:21:30.343Z
- **NS-149 AC vs backlog:** match Notion — shared 「這一頁夠了」 on glossary / Daily 「這是什麼」 / dual-theme bridge / in-lesson; return to entry context; never auto-open next; optional secondary 「下一個好奇」; mid-path updates NS-106 resume; no XP/streak/FOMO; telemetry close vs nudge accept + time-to-close; agency copy
- **Dependencies:** NS-95 ✅, NS-47 ✅, NS-134 ✅ (soft: NS-121, NS-106, NS-148, NS-68)
- **New stories in Notion not in backlog:** none (latest still NS-340/NS-341 from 2026-12-23)
- **Current story:** NS-149
- **Notion status:** NS-149 → In progress
- **Inferred files:** ExploreSessionClose; ExploreSessionFooter; DailyTermExplainSheet; GlossaryEntryView; DualThemeBridgeView; ExploreLessonView; ExploreHomeView nudge accept; Analytics; XCTest + Linux smoke

---
## 2026-12-22T16:05:00Z — Daily sync (NS-147 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-147](https://app.notion.com/p/3dd7161f1261812bbd5ddcd0ede704a2) + [Stories DB](collection://3ab7161f-1261-8003-ab0f-000bb8f0ac2c)
- **Notion last edited (spec page):** 2026-08-10T07:49:09.840Z (unchanged vs backlog)
- **NS-147 page last edited:** 2026-09-16T16:06:19.553Z
- **NS-147 AC vs backlog:** match Notion — `HepanFrictionSignal` (≥2 low rhythm meters or primary 沖/刑-class); calm 「難處天氣」 + lead + 「可選」 care move; ban 「不合」/「注定分手」/soulmate %; lens-respecting; 「何以如此」 + NS-67 starter; birth hidden; free readable; ≥5 friction + ≥5 ease fixtures; analytics `hepan_friction_shown` / `hepan_friction_optional_move_tapped`
- **Dependencies:** NS-105 ✅, NS-36 ✅, NS-50 ✅, NS-51 ✅ (soft: NS-91, NS-118, NS-133, NS-67, NS-119, NS-144 pattern)
- **New stories in Notion not in backlog:** **NS-338**, **NS-339** appended (Stories DB Name NS-338/NS-339; Story ID column offset +1)
- **Current story:** NS-147
- **Notion status:** NS-147 → In progress
- **Inferred files:** HepanFrictionSignal; HepanFrictionCompositionView; HepanRhythmScoreView mute; MatchHomeView; Analytics; hepan_friction.py; XCTest + Linux smoke

---
## 2026-12-21T16:05:00Z — Daily sync (NS-146 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-146](https://app.notion.com/p/3dd7161f126181d09da2e7bb688722c5) + [Stories DB](collection://3ab7161f-1261-8003-ab0f-000bb8f0ac2c)
- **Notion last edited (spec page):** 2026-08-10T07:49:09.840Z (unchanged vs backlog)
- **NS-146 page last edited:** 2026-09-16T16:06:19.553Z
- **NS-146 AC vs backlog:** match Notion — calm 「解除合盤」 exit; equal-weight confirm; idempotent `/friends/{id}/revoke`; birth never in exit UI; no FOMO win-back; free always; analytics `hepan_revoke_opened` / `hepan_revoke_confirmed`
- **Dependencies:** NS-35 ✅, NS-90 ✅ (soft: NS-119, NS-132, NS-03, NS-50)
- **New stories in Notion not in backlog:** **NS-336**, **NS-337** appended (Stories DB Name NS-336/NS-337; Story ID column offset +1)
- **Current story:** NS-146
- **Notion status:** NS-146 → In progress
- **Inferred files:** HepanRevoke + ConfirmSheet; MatchHomeView friend-detail primary; APIClient `/friends/{id}/revoke`; idempotent revoke_friend; Analytics; XCTest + Linux smoke

---
## 2026-12-19T16:05:00Z — Daily sync (NS-144 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-144](https://app.notion.com/p/3dc7161f12618111a5f4dd332d4ddfdf) + [Stories DB](collection://3ab7161f-1261-8003-ab0f-000bb8f0ac2c)
- **Notion last edited (spec page):** 2026-08-10T07:49:09.840Z (unchanged vs backlog)
- **NS-144 page last edited:** 2026-09-15T16:16:41.954Z
- **NS-144 AC vs backlog:** match Notion story page — `HardDaySignal` from Daily payload (≥2 low-band meters or primary 忌); hard-day layout = calm weather + lead + 「可選」 move; ban 「今天什麼都別做」「大凶」「你注定」; muted NS-88 chrome; 忌 via NS-89 「緩一緩」; optional NS-102; free readable (NS-116); ≥5 hard + ≥5 soft fixtures; moderation rejects cruelty; analytics `daily_hard_day_shown` / `daily_hard_day_optional_move_tapped`
- **Dependencies:** NS-40 ✅, NS-88 ✅, NS-89 ✅, NS-102 ✅, NS-99 ✅, NS-116 ✅, NS-50 ✅, NS-51 ✅
- **New stories in Notion not in backlog:** none (latest still NS-331 from 2026-12-18)
- **Current story:** NS-144
- **Notion status:** NS-144 → In progress
- **Inferred files:** HardDaySignal; HardDayCompositionView; DailyHomeView; DailyWeatherScoreStrip muted; Analytics; hard_day.py; approved_daily_lines hard_day tags; XCTest + Linux smoke

---
## 2026-12-18T16:05:00Z — Daily sync (NS-143 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-143](https://app.notion.com/p/3db7161f126181e88e2bded9c056e664) + [Stories DB](collection://3ab7161f-1261-8003-ab0f-000bb8f0ac2c)
- **Notion last edited (spec page):** 2026-08-10T07:49:09.840Z (unchanged vs backlog)
- **NS-143 page last edited:** 2026-09-14T16:03:52.612Z
- **NS-143 AC vs backlog:** match Notion story page — notification + in-app 「稍後再看」; one snooze / ritual day; calm window `max(now+offset, quietHoursEnd, ritualClock)` in IANA; hide when 「今日已讀」; 繁中 no FOMO; Passive (NS-142) + NS-101 on re-fire; analytics `push_snooze_tapped` / `push_snooze_delivered`; Settings note; no new OS permission
- **Dependencies:** NS-34 ✅, NS-61 ✅, NS-87 ✅, NS-100 ✅, NS-101 ✅, NS-114 ✅, NS-128 ✅, NS-142 ✅, NS-50 ✅, NS-78 ✅
- **New stories in Notion not in backlog:** **NS-328**, **NS-329**, **NS-330**, **NS-331** appended (Stories DB Name NS-328…331; Story ID column offset +1)
- **Current story:** NS-143
- **Notion status:** NS-143 → In progress
- **Inferred files:** MorningSnooze (+ banner); PushCadenceSettings morningSnoozeActionId; PushNotificationService category; DailyReminderScheduler.snoozeMorningOnce; NorthStarApp quiet exit + delivered; DailyHomeView open-from-push offer; Profile 通知 note; Analytics; morning_snooze.py; XCTest + Linux smoke

---
## 2026-12-17T16:05:00Z — Daily sync (NS-142 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-142](https://app.notion.com/p/3db7161f126181c78bfbe4eacbc193fc) + [Stories DB](collection://3ab7161f-1261-8003-ab0f-000bb8f0ac2c)
- **Notion last edited (spec page):** 2026-08-10T07:49:09.840Z (unchanged vs backlog)
- **NS-142 page last edited:** 2026-09-14T16:03:52.612Z
- **NS-142 AC vs backlog:** match Notion story page — `PushInterruptionPolicy` Passive default for Daily morning + evening; APNs `interruption-level` always explicit; local `UNMutableNotificationContent.interruptionLevel` matches; no Time Sensitive / Critical entitlements; Settings 「不會用緊急通知打斷你」; analytics `push_interruption_level` + alert; regress NS-101/61/128
- **Dependencies:** NS-34 ✅, NS-61 ✅, NS-75 ✅, NS-101 ✅, NS-128 ✅, NS-50 ✅
- **New stories in Notion not in backlog:** **NS-326**, **NS-327** appended (Stories DB Name NS-326/NS-327; Story ID column offset +1)
- **Current story:** NS-142
- **Notion status:** NS-142 → In progress
- **Inferred files:** PushInterruptionPolicy (backend + iOS); APNsMessage.interruption_level; push_dispatch; DailyReminderScheduler; Profile 通知 note; Analytics; entitlements comments; XCTest + Linux smoke

---
## 2026-12-16T16:05:00Z — Daily sync (NS-141 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-141](https://app.notion.com/p/3da7161f1261817e90b8e45254cf55a2) + [Stories DB](collection://3ab7161f-1261-8003-ab0f-000bb8f0ac2c)
- **Notion last edited (spec page):** 2026-08-10T07:49:09.840Z (unchanged vs backlog)
- **NS-141 page last edited:** 2026-09-13T16:05:21.015Z
- **NS-141 AC vs backlog:** match Notion story page — Stage A only when unread + first open of local day + morning window 05:00–10:59; Stage A = identity + 「今日一句」 + soft CTAs; Stage B after scroll ~50% or 「展開今日」; ink settle ≤1.5s respects Reduce Motion; Settings 「醒神漸顯」 default ON; completed day → NS-98 glance never restarts staging; analytics `morning_staged_open` / `morning_stage_b_expand` / `morning_stage_b_scroll`
- **Dependencies:** NS-99 ✅, NS-63 ✅, NS-88 ✅, NS-89 ✅, NS-78 ✅, NS-98 ✅, NS-113 ✅
- **New stories in Notion not in backlog:** **NS-324**, **NS-325** appended (Stories DB Name NS-324/NS-325; Story ID column offset +1)
- **Current story:** NS-141
- **Notion status:** NS-141 → In progress
- **Inferred files:** MorningRevealCoordinator; MorningRevealSettingsToggle; DailyHomeView Stage A/B; MorningLeadView showsDualPeek; Profile 晨間儀式 toggle; Analytics; XCTest + Linux smoke

---
## 2026-12-14T16:05:00Z — Daily sync (NS-139 run)


- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-139](https://app.notion.com/p/3d97161f126181a88286d877b9e3c431) + [Stories DB](collection://3ab7161f-1261-8003-ab0f-000bb8f0ac2c)
- **Notion last edited (spec page):** 2026-08-10T07:49:09.840Z (unchanged vs backlog)
- **NS-139 page last edited:** 2026-09-12T16:04:21.240Z
- **NS-139 AC vs backlog:** match Notion story page — `ReentryPolicy` mid-quiet band default `daysSilent ∈ [7, 13]`; one-shot welcome 繁中/EN; CTA → Daily; omit NS-65 catch-up + NS-71 long-chapter; Pause (NS-124) wins; analytics `mid_quiet_reentry_*`; once per return episode
- **Dependencies:** NS-65 ✅, NS-71 ✅, NS-124 ✅, NS-70 ✅, NS-63 ✅, NS-50 ✅
- **New stories in Notion not in backlog:** **NS-320**, **NS-321**, **NS-322**, **NS-323** appended (Stories DB Name NS-320…323; Story ID column offset +1)
- **Current story:** NS-139
- **Notion status:** NS-139 → In progress
- **Inferred files:** ReentryPolicy midQuiet; MidQuietReentry + Sheet; RootView; Analytics; MorningConsecutiveBridge comments; XCTest + Linux smoke

---
## 2026-12-13T16:05:00Z — Daily sync (NS-138 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-138](https://app.notion.com/p/3d97161f12618181bdcbda980da42763) + [Stories DB](collection://3ab7161f-1261-8003-ab0f-000bb8f0ac2c)
- **Notion last edited (spec page):** 2026-08-10T07:49:09.840Z (unchanged vs backlog)
- **NS-138 page last edited:** 2026-09-12T16:04:21.240Z
- **NS-138 AC vs backlog:** match Notion story page — WidgetKit AppIntent marks day-bound received; perform() App Group + reload, no openAppWhenRun; medium interactive 「今日已收」; same SoT as NS-78; non-control tap → Daily; no streak/flame; free (no paywall); analytics widget_mark_received*
- **Dependencies:** NS-62 ✅, NS-78 ✅
- **New stories in Notion not in backlog:** **NS-318**, **NS-319** appended (Stories DB Name NS-318/NS-319; Story ID column offset +1)
- **Current story:** NS-138
- **Notion status:** NS-138 → In progress
- **Inferred files:** WidgetMarkReceived; MarkDailyReceivedIntent; DailyGuidanceWidget; MorningRitualStore App Group mirror; Analytics; RootView flush; XCTest + Linux smoke

---
## 2026-12-11T16:03:00Z — Daily sync (NS-136 run)


- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-136](https://app.notion.com/p/3d87161f1261811e8e08f8664036f1da) + [Stories DB](collection://3ab7161f-1261-8003-ab0f-000bb8f0ac2c)
- **Notion last edited (spec page):** 2026-08-10T07:49:09.840Z (unchanged vs backlog)
- **NS-136 page last edited:** 2026-09-11T16:04:05.780Z
- **NS-136 AC vs backlog:** match Notion story page — finite post-reveal 「兩種視角」 before NS-92; 八字=時間節奏 / 紫微=人生領域; optional 「先看八字」/「先看紫微」 peeks; primary 「看看今日指引」; skippable; no OS/Apple/friends/paywall; no 十二宮/十神 dump; analytics onboarding_dual_lens_*; Reduce Motion + VoiceOver
- **Dependencies:** NS-24 ✅, NS-92 ✅
- **New stories in Notion not in backlog:** **NS-314**, **NS-315** appended (Stories DB Name NS-314/NS-315; Story ID column offset +1)
- **Current story:** NS-136
- **Notion status:** NS-136 → In progress
- **Inferred files:** OnboardingDualLens; OnboardingDualLensView; OnboardingView wire; Analytics; XCTest + Linux smoke

---
## 2026-12-10T16:05:00Z — Daily sync (NS-135 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-135](https://app.notion.com/p/3d77161f1261810ea547ef80e4137a94) + [Stories DB](collection://3ab7161f-1261-8003-ab0f-000bb8f0ac2c)
- **Notion last edited (spec page):** 2026-08-10T07:49:09.840Z (unchanged vs backlog)
- **NS-135 page last edited:** 2026-09-10T16:06:43.961Z
- **NS-135 AC vs backlog:** match Notion story page — `learned_term_ids` from NS-68/95/134/107; ≤1 day-bound 「溫故 · 你學過」; finite sheet 白話≤60 + 「再看術語」(NS-134) + 「先回到今日」; ≤1/day + suppress opened-today; no push; recognition copy only; empty intersection → nothing; telemetry show→open→return distinct from NS-64/121
- **Dependencies:** NS-47 ✅, NS-64 ✅, NS-95 ✅, NS-68 ✅, NS-107 ✅, NS-134 ✅
- **New stories in Notion not in backlog:** **NS-312**, **NS-313** appended (Stories DB Name NS-312/NS-313; Story ID column offset +1)
- **Current story:** NS-135
- **Notion status:** NS-135 → In progress
- **Inferred files:** WenGuResurface; WenGuResurfaceView; DailyHomeView wire; learn hooks (Explore/term/expand/locate); Analytics; XCTest + Linux smoke

---
## 2026-12-09T16:02:00Z — Daily sync (NS-134 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-134](https://app.notion.com/p/3d77161f126181ea8762da97fa7252aa) + [Stories DB](collection://3ab7161f-1261-8003-ab0f-000bb8f0ac2c)
- **Notion last edited (spec page):** 2026-08-10T07:49:09.840Z (unchanged vs backlog)
- **NS-134 page last edited:** 2026-09-10T16:06:43.961Z
- **NS-134 AC vs backlog:** match Notion story page — 白話 first ≤80 words; 「想學再說」 in-place 術語 + mechanic; 「在你的盤」 or glossary/NS-68 fallback; session depth preference (cold open = 白話); dual-system plain then separate 八字/紫微 terms; telemetry `explain_expand` / `explain_time_on_card` / `explain_return_explore_24h`; ban FOMO/medical/marketplace
- **Dependencies:** NS-47 ✅, NS-38 ✅, NS-95 ✅, NS-68 ✅
- **New stories in Notion not in backlog:** **NS-310**, **NS-311** appended (Stories DB Name NS-310/NS-311; Story ID column offset +1)
- **Current story:** NS-134
- **Notion status:** NS-134 → In progress
- **Inferred files:** ProgressiveExplain; ProgressiveExplainCard; DailyTermExplainSheet / GlossaryEntryView / InterpretationCardLoader wire; Analytics; XCTest + Linux smoke

---
## 2026-12-08T16:05:00Z — Daily sync (NS-133 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-133](https://app.notion.com/p/3d67161f126181bdb7b1e7bd0f63518e) + [Stories DB](collection://3ab7161f-1261-8003-ab0f-000bb8f0ac2c)
- **Notion last edited (spec page):** 2026-08-10T07:49:09.840Z (unchanged vs backlog)
- **NS-133 page last edited:** 2026-09-09T16:17:03.762Z
- **NS-133 AC vs backlog:** match Notion story page — 合盤 「何以如此」 dual provenance near weather / today glance; ≥1 八字 + ≥1 紫微 (or soft-diverge); agency/weather copy; finite sheet; NS-119 summary scope; free MVP; analytics `hepan_why_open` / `hepan_why_complete` / `hepan_why_dual_shown`; self-only 「在命盤看看」
- **Dependencies:** NS-36 ✅, NS-105 ✅, NS-118 ✅, NS-91 ✅, NS-119 ✅, NS-102 ✅, NS-40 ✅
- **New stories in Notion not in backlog:** **NS-308**, **NS-309** appended (Stories DB count 310 / max Story ID 310 → Name NS-309)
- **Current story:** NS-133
- **Notion status:** NS-133 → In progress
- **Inferred files:** HepanWhyProvenance; HepanWhyProvenanceView; MatchHomeView wire; Analytics; XCTest + Linux smoke

---
## 2026-12-06T16:10:00Z — Daily sync (NS-131 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-131](https://app.notion.com/p/3d57161f126181e6a3bfd033ac0294c9) + [Stories DB](collection://3ab7161f-1261-8003-ab0f-000bb8f0ac2c)
- **Notion last edited (spec page):** 2026-08-10T07:49:09.840Z (unchanged vs backlog)
- **NS-131 page last edited:** 2026-09-08T16:04:47.898Z
- **NS-131 AC vs backlog:** match Notion story page — sentence-first Stories composition; meters/忌 hidden; optional 「附上今日氣象」; ban list; analytics `daily_stories_share_render` / `daily_stories_share_meter_opt_in`; snapshot fixtures
- **Dependencies:** NS-46 ✅, NS-103 ✅, NS-99 ✅, NS-88 ✅, NS-130 ✅, NS-63 ✅, NS-50 ✅
- **New stories in Notion not in backlog:** **NS-304**, **NS-305** appended (Stories DB count 306 / max Story ID 306 → Name NS-305)
- **Current story:** NS-131
- **Notion status:** NS-131 → In progress
- **Inferred files:** DailyShareComposition; ShareCardService/Preview/DTO; DailyHomeView toggle; Analytics; share_card.py composition; XCTest + Linux smoke

---
## 2026-12-04T16:10:00Z — Daily sync (NS-129 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-129](https://app.notion.com/p/3d47161f1261816a92c7cb383ffb078d) + [Stories DB](collection://3ab7161f-1261-8003-ab0f-000bb8f0ac2c)
- **Notion last edited (spec page):** 2026-08-10T07:49:09.840Z (unchanged vs backlog)
- **NS-129 page last edited:** 2026-09-07T16:06:41.285Z
- **NS-129 AC vs backlog:** refreshed from Notion — full ACs match story page
  - After first Daily value + `.notDetermined`: prefer provisional request (no interruptive dialog)
  - While `.provisional`: ≤1× morning 「今日一句」; no evening / promo / badge FOMO
  - Soft-ask distinguishes provisional → upgrade / notDetermined → Allow / denied → Settings
  - Never non-provisional `requestAuthorization` from onboarding (NS-93)
  - Provisional Turn Off → denied; Settings recovery only (no immediate standard re-prompt)
  - Profile status: 「通知中心試用中 / 鎖屏提醒已開 / 已關閉」
  - Analytics: `push_auth_status` / `push_provisional_granted` / `push_upgrade_soft_ask_*`
  - QA: Reduce Motion; 繁中; NS-101 lint; Pause/mute/quiet hours still apply
- **Dependencies:** NS-86 ✅, NS-93 ✅, NS-101 ✅, NS-61 ✅, NS-75 ✅, NS-34 ✅, NS-115 ✅, NS-50 ✅
- **New stories in Notion not in backlog:** none (Stories DB count 302 / max Story ID 302 → NS-301 already synced)
- **Current story:** NS-129
- **Notion status:** NS-129 → In progress
- **Inferred files:** NotificationPermissionGateway; Coordinator/SoftAsk/DailyHome/Scheduler/Profile; Analytics; XCTest + Linux smoke

---
## 2026-12-03T16:10:00Z — Daily sync (NS-128 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-128](https://app.notion.com/p/3d47161f12618107bfc0dc9d17cf9a10) + [Stories DB](collection://3ab7161f-1261-8003-ab0f-000bb8f0ac2c)
- **Notion last edited (spec page):** 2026-08-10T07:49:09.840Z (unchanged vs backlog)
- **NS-128 page last edited:** 2026-09-07T16:06:41.285Z
- **NS-128 AC vs backlog:** refreshed from Notion (was stub AC) — full ACs now match story page
  - Persist `timezone_iana` (IANA id, not raw offset); refresh on significant change
  - Quiet hours + ritual clock evaluate in IANA at **send time**
  - Quiet-hours after TZ shift → **defer** to next allowed window (never fire-through / silent-drop)
  - Shared `ritual_local_date = YYYY-MM-DD` for push ↔ Daily ↔ widget
  - TZ change: cancel pending locals, reschedule once; no catch-up multi-push
  - DST: one send max per ritual local date
  - Low-confidence TZ: conservative defer; overwrite on next reliable read
  - Analytics: `push_tz_updated` / `push_deferred_quiet_hours` / `push_ritual_day_key`
  - Precedence: Pause → mute → quiet hours → already-done → cooldown → send
- **Dependencies:** NS-61 ✅, NS-87 ✅, NS-34 ✅, NS-75 ✅, NS-100 ✅, NS-113 ✅, NS-110 ✅, NS-50 ✅, NS-114 ✅
- **New stories in Notion not in backlog:** **NS-298**, **NS-299**, **NS-300**, **NS-301** appended
- **Current story:** NS-128
- **Notion status:** NS-128 → In progress
- **Inferred files:** UserLocalTime; DailyReminderScheduler; PushNotificationService; PushCadenceSettings; RootView; Analytics; XCTest + Linux smoke; backend user_local_time + push_cadence/dispatch

---

## 2026-12-02T16:02:59Z — Daily sync (NS-127 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-127](https://app.notion.com/p/3d37161f126181958356d613c45c6f40) + [Stories DB](collection://3ab7161f-1261-8003-ab0f-000bb8f0ac2c)
- **Notion last edited (spec page):** 2026-08-10T07:49:09.840Z (unchanged vs backlog)
- **NS-127 page last edited:** 2026-09-06T16:07:40.627Z
- **NS-127 AC vs backlog:** refreshed from Notion (was stub AC) — full ACs now match story page
  - Trigger: first open day N when N−1 `daily_complete` and no NS-65/71/124 sheet
  - UI: 「昨日已收 · 今日新氣」 + optional identity; auto-clear ~2s or first scroll
  - Bind today via NS-113 — never replay yesterday as catch-up
  - Yesterday incomplete → normal morning; zero guilt
  - Gap ≥2 → NS-65/71 win; same-day complete → NS-98 wins
  - No streak / Day 12 / red X / XP chrome
  - Analytics: `morning_consecutive_bridge_shown` (boolean props only)
- **Dependencies:** NS-78 ✅, NS-113 ✅, NS-99 ✅ (soft exclusivity NS-65/71/98/124)
- **New stories in Notion not in backlog:** **NS-296**, **NS-297** appended
- **Current story:** NS-127
- **Notion status:** NS-127 → In progress
- **Inferred files:** MorningConsecutiveBridge; BridgeView; DailyHomeView; RootView reentry claim; Analytics; XCTest + Linux smoke

---

## 2026-12-01T16:10:00Z — Daily sync (NS-126 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-126](https://app.notion.com/p/3d37161f1261817c8b6af011904ac37f) + [Stories DB](collection://3ab7161f-1261-8003-ab0f-000bb8f0ac2c)
- **Notion last edited (spec page):** 2026-08-10T07:49:09.840Z (unchanged vs backlog)
- **NS-126 page last edited:** 2026-09-06T16:07:40.627Z
- **NS-126 AC vs backlog:** refreshed from Notion (was stub AC) — full ACs now match story page
  - Optional cue: chips 喝完水後 / 咖啡後 / 出門前 / 梳洗後 + free-text ≤12; default unset
  - Home NS-60 shows 「接在{cue}之後」 when set; unset = no placeholder
  - Not a push / quiet-hours / streak; NS-87 independent
  - First offer after ≥1 NS-78 complete; dismissible 「先不用」; never mid-onboarding
  - Settings → 晨間儀式 edit/clear
  - 繁中 primary / EN secondary; agency tone
  - Analytics: morning_cue_set / cleared / home_tap (hash or length only for free-text)
- **Dependencies:** NS-60 ✅, NS-63 ✅, NS-77 ✅, NS-78 ✅, NS-113 ✅
- **New stories in Notion not in backlog:** none since 2026-11-30
- **Current story:** NS-126
- **Notion status:** NS-126 → In progress
- **Inferred files:** MorningStackCue; Sheet/Editor; MorningRitualCTA; ChartHomeView; DailyHomeView; ProfileView; Analytics; XCTest + Linux smoke

---

## 2026-11-30T16:10:00Z — Daily sync (NS-125 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-125](https://app.notion.com/p/3d27161f126181e6a02af2fbf9384e0a) + [Stories DB](collection://3ab7161f-1261-8003-ab0f-000bb8f0ac2c)
- **Notion last edited (spec page):** 2026-08-10T07:49:09.840Z (unchanged vs backlog)
- **NS-125 page last edited:** 2026-09-05T16:05:52.562Z
- **NS-125 AC vs backlog:** refreshed from Notion (was stub AC) — full ACs now match story page
  - Settings: three modes 繁中/EN; default 「今日一句」
  - App Group `glance_mode` + NS-110 fields; WidgetKit switches face per mode
  - 「已收到」優先 when completed_today; else 今日一句
  - Identity-only: 日主·命宮 + optional date; no guidance/scores/宜忌
  - Pause wins over mode; deep-link unchanged
  - Analytics: widget_glance_mode_set, widget_face_rendered
  - 水墨; no streak / unread FOMO / casino meters
- **Dependencies:** NS-62 ✅, NS-110 ✅
- **New stories in Notion not in backlog:** **NS-292**, **NS-293**, **NS-294**, **NS-295** appended
- **Current story:** NS-125
- **Notion status:** NS-125 → In progress
- **Inferred files:** WidgetGlanceMode; Payload/Bridge/Publisher/Store; DailyGuidanceWidget; ProfileView picker; Analytics; XCTest + Linux smoke

---

## 2026-11-29T16:04:45Z — Daily sync (NS-124 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-124](https://app.notion.com/p/3d27161f126181afbf35ef0f45796a4a) + [Stories DB](collection://3ab7161f-1261-8003-ab0f-000bb8f0ac2c)
- **Notion last edited (spec page):** 2026-08-10T07:49:09.840Z (unchanged vs backlog)
- **NS-124 page last edited:** 2026-09-05T16:05:52.562Z
- **NS-124 AC vs backlog:** refreshed from Notion (was stub AC) — full ACs now match story page
  - One-shot `show_pause_resume` when `pause_until` clears (timer / early resume)
  - 「暫停結束 · 歡迎回來」 sheet affirms chosen rest; 繁中 primary / EN secondary
  - Primary CTA → 今日指引; dismissible; no paywall first frame
  - Supersedes NS-65 catch-up / NS-71 missed-N framing for that open
  - During Pause: keep NS-70 paused UI (no premature resume sheet)
  - Widget republish returns to normal today teaser after resume
  - Analytics: pause_resume_shown / continue / dismiss
- **Dependencies:** NS-70 ✅
- **New stories in Notion not in backlog:** **NS-290**, **NS-291** appended
- **Current story:** NS-124
- **Notion status:** NS-124 → In progress
- **Inferred files:** PauseResume + Sheet; ReentryPolicy pauseResume band; RootView; Analytics; XCTest + Linux smoke

---

## 2026-11-28T16:04:16Z — Daily sync (NS-123 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-123](https://app.notion.com/p/3d17161f126181f0a0ddea5579cadc5b) + [Stories DB](collection://3ab7161f-1261-8003-ab0f-000bb8f0ac2c)
- **Notion last edited (spec page):** 2026-08-10T07:49:09.840Z (unchanged vs backlog)
- **NS-123 page last edited:** 2026-09-04T16:07:35.860Z
- **NS-123 AC vs backlog:** refreshed from Notion (was stub AC) — full ACs now match story page
  - Reorder: birth date before gender (Splash/Welcome unchanged; time/city/定盤 after gender)
  - 「排盤用」 why-first framing for 紫微大運起運 / 陰陽配對 — 繁中 primary / EN secondary
  - Engine values female/male only; validation blocks continue with kind hint
  - No OS permission / Apple / friends / paywall on gender step
  - Analytics: onboarding_gender_shown / onboarding_gender_selected (step index)
  - Profile edit shares why-copy; VoiceOver + Reduce Motion OK
- **Dependencies:** NS-22 ✅, NS-23 ✅, NS-50 ✅
- **New stories in Notion not in backlog:** **NS-288**, **NS-289** appended
- **Current story:** NS-123
- **Notion status:** NS-123 → In progress
- **Inferred files:** OnboardingGenderWhy; OnboardingView reorder; BirthDataEditorView; Analytics; XCTest + Linux smoke

---

## 2026-11-27T16:04Z — Daily sync (NS-122 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-122](https://app.notion.com/p/3d17161f12618170bad5e4815fc78080) + [Stories DB](collection://3ab7161f-1261-8003-ab0f-000bb8f0ac2c)
- **Notion last edited (spec page):** 2026-08-10T07:49:09.840Z (unchanged vs backlog)
- **NS-122 page last edited:** 2026-09-04T16:07:35.860Z
- **NS-122 AC vs backlog:** refreshed from Notion (was stub AC) — full ACs now match story page
  - Persist draft past Welcome (gender/calendar/date/time/city/displayName/lastStep)
  - Cold launch resume: 「接著排盤」 + quieter 「重新開始」
  - Resume restores fields + last step; restart clears without shame
  - finish() clears draft atomically; no account required
  - No OS notification / Apple / friends prompts on resume path
  - Analytics: onboarding_draft_saved / resume_shown / continued / restarted
- **Dependencies:** NS-22 ✅, NS-23 ✅, NS-50 ✅
- **New stories in Notion not in backlog:** **NS-285**, **NS-286**, **NS-287** appended
- **Current story:** NS-122
- **Notion status:** NS-122 → In progress
- **Inferred files:** OnboardingDraft; OnboardingDraftResumeView; OnboardingView; Analytics; XCTest + Linux smoke

---

## 2026-11-24T16:05Z — Daily sync (NS-119 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-119](https://app.notion.com/p/3cf7161f126181649bced5487a55423c) + [Stories DB](collection://3ab7161f-1261-8003-ab0f-000bb8f0ac2c)
- **Notion last edited (spec page):** 2026-08-10T07:49:09.840Z (unchanged vs backlog)
- **NS-119 page last edited:** 2026-09-02T16:03:49.210Z (unchanged)
- **NS-119 AC vs backlog:** refreshed from Notion (was stub AC) — full ACs now match story page
  - Default post-accept = 合盤摘要 only (not full interactive 命盤)
  - 「互相可見命盤」 requires mutual opt-in; one-sided = pending
  - Birth time/place never on summary; gated with full visibility
  - Revoke full-visibility anytime without deleting friendship
  - Free 1-friend comparison useful at summary scope
  - Analytics: hepan_visibility_default_view / opt_in_pending / mutual_enabled / revoked
  - 繁中 primary
- **Dependencies:** NS-90 ✅, NS-35 ✅, NS-105 ✅, NS-25–29 ✅, NS-03 ✅
- **New stories in Notion not in backlog:** **NS-280**, **NS-281** appended
- **Current story:** NS-119
- **Notion status:** NS-119 → In progress
- **Inferred files:** HepanVisibilityScope; HepanVisibilityScopeView; FriendshipDTOs / friendships service+API; MatchHomeView; Analytics; XCTest + Linux smoke

---


## 2026-11-22T16:03Z — Daily sync (NS-117 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-117](https://app.notion.com/p/3ce7161f126181cda3c4cec7af9a009c) + [Stories DB](collection://3ab7161f-1261-8003-ab0f-000bb8f0ac2c)
- **Notion last edited (spec page):** 2026-08-10T07:49:09.840Z (unchanged vs backlog)
- **NS-117 page last edited:** 2026-09-01T16:06:02.051Z (unchanged)
- **NS-117 AC vs backlog:** identical — no AC text updates required
  - Payload-driven `divergence: soft | none` (absent → none); no new engine math
  - When none: no empty 「兩種天氣」 chrome
  - When soft: label 「兩種天氣」; two lens lines ≤1–2 sentences + one bridge ≤1 sentence (agency)
  - Ban: 「互相矛盾所以不准」, pick-the-true-fate, 大凶/red-alert, paywall-before-divergence, FOMO unlock
  - Free tier: soft-divergence readable (never blur disagreement)
  - Below lead / after dual peek (respect NS-99 first viewport)
  - Optional one-hop chip to 命盤 or NS-102 provenance
  - Analytics: daily_divergence_shown / bazi_focus / ziwei_focus / chart_handoff
- **Dependencies:** NS-32 ✅, NS-74 ✅, NS-40 ✅, NS-99 ✅, NS-102 ✅, NS-50 ✅
- **New stories in Notion not in backlog:** **NS-276**, **NS-277** appended
- **Current story:** NS-117
- **Notion status:** NS-117 → In progress
- **Inferred files:** DailySoftDivergence; DailySoftDivergenceView; DailyGuidance payload; DailyHomeView; Analytics; XCTest + Linux smoke

---

## 2026-11-21T16:04Z — Daily sync (NS-116 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-116](https://app.notion.com/p/3ce7161f1261812eb800f15201143c6a) + [Stories DB](collection://3ab7161f-1261-8003-ab0f-000bb8f0ac2c)
- **Notion last edited (spec page):** 2026-08-10T07:49:09.840Z (unchanged vs backlog)
- **NS-116 page last edited:** 2026-09-01T16:06:02.051Z (unchanged)
- **NS-116 AC vs backlog:** identical — no AC text updates required
  - Cold open / morning land: no StoreKit / soft-paywall before lead readable
  - Mid-scroll of 「今日一句」 / dual peek / 何以如此 / scores / 宜忌: no interrupting paywall
  - Free lead + ≥1 focus domain + 宜忌 agency list readable on free tier
  - Soft-ask only after 「今日已讀」 or Premium-labeled depth tap; never timed pop
  - Copy ban: no 「今日運勢將過期」, no blur-as-fear on lead, no medical/financial guarantees
  - Analytics: `daily_paywall_blocked_mid_ritual` (0 happy path), `daily_soft_upsell_after_complete`, `daily_soft_upsell_dismiss`
  - Snapshot / UI tests: free Premium=false path to 「今日已讀」 with no modal
- **Dependencies:** NS-42 ✅, NS-32 ✅, NS-74 ✅, NS-99 ✅, NS-78 ✅, NS-50 ✅
- **New stories in Notion not in backlog:** none (NS-272–275 already synced 2026-11-20)
- **Current story:** NS-116
- **Notion status:** NS-116 → In progress
- **Inferred files:** DailyRitualPaywallPolicy; DailyRitualSoftUpsellBanner; DailyHomeView / DailyWeatherScoreStrip; Analytics; XCTest + Linux smoke

---

## 2026-11-20T16:10Z — Daily sync (NS-115 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-115](https://app.notion.com/p/3cd7161f12618154bb5bddfe5f9f9a4d) + [Stories DB](collection://3ab7161f-1261-8003-ab0f-000bb8f0ac2c)
- **Notion last edited (spec page):** 2026-08-10T07:49:09.840Z (unchanged vs backlog)
- **NS-115 page last edited:** 2026-08-31T16:06:54.994Z (unchanged)
- **NS-115 AC vs backlog:** identical — no AC text updates required
  - Prefs list 「晨間指引」 + 「晚間收束」 as separate toggles with benefit copy
  - Category OFF cancels that category only (no OS revoke / other category)
  - Quiet hours / ritual clock / Pause / already-done / cooldown still apply
  - Soft-ask promises morning category only; evening never required for Allow
  - No marketing/「升級」 category; no Settings unread red-dot FOMO
  - Analytics: `push_category_toggled` (category, on|off) correlate with `push_opt_out`
  - QA: VoiceOver / bilingual / Reduce Motion / ink-wash prefs
- **Dependencies:** NS-61 ✅, NS-37 ✅, NS-86 ✅, NS-87 ✅, NS-34 ✅, NS-97 ✅, NS-66 ✅, NS-114 ✅
- **New stories in Notion not in backlog:** **NS-272**, **NS-273**, **NS-274**, **NS-275** appended
- **Current story:** NS-115
- **Notion status:** NS-115 → In progress
- **Inferred files:** NotificationCategory; ProfileView / DailyReminderScheduler / SoftAsk; Analytics; XCTest + Linux smoke

---

## 2026-11-18T16:05Z — Daily sync (NS-113 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-113](https://app.notion.com/p/3cc7161f1261815db340e27b4d08f017) + [Stories DB](collection://3ab7161f-1261-8003-ab0f-000bb8f0ac2c)
- **Notion last edited (spec page):** 2026-08-10T07:49:09.840Z (unchanged vs backlog)
- **NS-113 page last edited:** 2026-08-30T16:07:38.729Z (unchanged)
- **NS-113 AC vs backlog:** identical — no AC text updates required
  - Daily keyed by local calendar day (align NS-110 App Group)
  - scenePhase → .active rebinds when bound_day ≠ today before lead paint
  - NSCalendarDayChanged / significantTimeChangeNotification while foreground
  - New day ⇒ unread morning (no yesterday NS-78/98/112 carry)
  - Never yesterday 「今日一句」 with today’s chrome; calm skeleton if not ready
  - Dated deep links keep intended day; undated morning opens = today
  - Analytics: daily_day_rollover trigger=foreground|calendar_day_changed|cold_open
  - No Live Activities; no “you missed yesterday” fear banner
- **Dependencies:** NS-32 ✅, NS-74 ✅, NS-73 ✅, NS-78 ✅, NS-98 ✅, NS-112 ✅, NS-110 ✅, NS-50 ✅
- **New stories in Notion not in backlog:** none (NS-268/269 already synced 2026-11-17)
- **Current story:** NS-113
- **Notion status:** NS-113 → In progress
- **Inferred files:** LocalCalendarDay; RootView / DailyHomeView / NorthStarApp wire; Analytics; XCTest + Linux smoke

---

## 2026-11-17T16:05Z — Daily sync (NS-112 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-112](https://app.notion.com/p/3cc7161f126181649008c9b97062e115) + [Stories DB](collection://3ab7161f-1261-8003-ab0f-000bb8f0ac2c)
- **Notion last edited (spec page):** 2026-08-10T07:49:09.840Z (unchanged vs backlog)
- **NS-112 page last edited:** 2026-08-30T16:07:38.729Z (unchanged)
- **NS-112 AC vs backlog:** identical — no AC text updates required
  - Unread Daily: at most one 「今日可做」 before/adjacent to 「今日已讀」 (after NS-99 lead)
  - Agency-framed copy; never 必須 / 大凶 / fear FOMO
  - Source: NS-89 「可選」 / soft action from daily payload — no new engine; no upsell
  - Skip first-class: 「略過」 or 「今日已讀」 without select still completes (NS-78)
  - Optional acknowledgment only — no timer / streak / XP / guilt ping
  - Same-day re-open (NS-98) does not re-ask; glance may show chosen line
  - Analytics: `morning_micro_intent_shown`, `morning_micro_intent_chosen`, `morning_micro_intent_skipped`
  - 繁中 primary / EN secondary; Spec §4.2 tone
- **Dependencies:** NS-99 ✅, NS-78 ✅, NS-89 ✅, NS-32 ✅, NS-74 ✅, NS-50 ✅
- **New stories in Notion not in backlog:** **NS-268**, **NS-269** appended
- **Current story:** NS-112
- **Notion status:** NS-112 → In progress
- **Inferred files:** MorningMicroIntent + View; MorningLeadView / DailyHomeView / SameDayReopenGlanceView wire; Analytics; XCTest + Linux smoke

---

## 2026-11-16T16:06Z — Daily sync (NS-111 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-111](https://app.notion.com/p/3cb7161f126181c69e08e843416d4671) + [Stories DB](collection://3ab7161f-1261-8003-ab0f-000bb8f0ac2c)
- **Notion last edited (spec page):** 2026-08-10T07:49:09.840Z (unchanged vs backlog)
- **NS-111 page last edited:** 2026-08-29T16:06:12.223Z (unchanged)
- **NS-111 AC vs backlog:** identical — no AC text updates required
  - Toggle ON + open + save note **or** 「收起今晚」 → 「今晚已收」 complete
  - Same calendar night re-open → completed glance (NS-98 spirit)
  - Evening local notif actions: open / snooze once / 「今晚略過」
  - No streak-broken / bad-night / missed-night counters
  - Counts toward NS-61 daily cap; Pause (NS-70) suppresses evening
  - Analytics: `evening_complete`, `evening_snooze`, `evening_skip`, `evening_reopen_glance`
  - 繁中 primary; reflective; no sleep-anxiety medical claims
- **Dependencies:** NS-66 ✅, NS-97 ✅, NS-78 ✅, NS-61 ✅, NS-70 ✅, NS-50 ✅
- **New stories in Notion not in backlog:** **NS-264**, **NS-265**, **NS-266**, **NS-267** appended
- **Current story:** NS-111
- **Notion status:** NS-111 → In progress
- **Inferred files:** EveningComplete + GlanceView; EveningWindDownCard close CTA; DailyHomeView; Push categories/scheduler; Analytics; XCTest + Linux smoke

---

## 2026-11-15T16:08Z — Daily sync (NS-110 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-110](https://app.notion.com/p/3cb7161f12618141b1dcf9aa73632b2f) + [Stories DB](collection://3ab7161f-1261-8003-ab0f-000bb8f0ac2c)
- **Notion last edited (spec page):** 2026-08-10T07:49:09.840Z (unchanged vs backlog)
- **NS-110 page last edited:** 2026-08-29T16:06:12.223Z (unchanged)
- **NS-110 AC vs backlog:** identical — no AC text updates required
  - App Group payload: `calendar_day` + identity + teaser + optional 「已讀」; TimelineProvider ignores non-today cache
  - Timeline: midnight entry + `reloadTimelines` after Daily / 「今日已讀」
  - Waiting: 「今日指引準備中」 — not yesterday’s line / fear / paywall
  - `widgetURL` + cold/warm open → Daily for that calendar day
  - Pause face calm; optional 「已收到 · 明日再候」 after 已讀
  - Analytics: `widget_freshness_ok`, `widget_stale_waiting`, `widget_tap`, `widget_deeplink_miss`
- **Dependencies:** NS-62 ✅, NS-96 ✅, NS-70 ✅, NS-78 ✅, NS-99 ✅, NS-50 ✅
- **New stories in Notion not in backlog:** **NS-262**, **NS-263** appended
- **Current story:** NS-110
- **Notion status:** NS-110 → In progress
- **Inferred files:** WidgetDailyBridge + Payload/Publisher/DeepLink; DailyGuidanceWidget timeline; AppNavigationStore day; Analytics; XCTest + Linux smoke

---

## 2026-11-13T16:05Z — Daily sync (NS-108 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-108](https://app.notion.com/p/3ca7161f12618153bb75ece7697fa517) + [Stories DB](collection://3ab7161f-1261-8003-ab0f-000bb8f0ac2c)
- **Notion last edited (spec page):** 2026-08-10T07:49:09.840Z (unchanged vs backlog)
- **NS-108 page last edited:** 2026-08-28T16:10:25.186Z (unchanged)
- **NS-108 AC vs backlog:** identical — no AC text updates required
  - Explicit 「時辰不詳 / 不確定」 → `birthTimePrecision = unknown`
  - No silent noon / mid-時辰 presented as chosen time
  - Climax honesty chip; no confident 命宮主星 when unknown
  - Still reaches free 每日; soft 「稍後用定盤確認」 → Profile / NS-23
  - Daily / chart confidence notes; 日主-led guidance remains
  - Analytics: `onboarding_time_precision_unknown`, `onboarding_unknown_to_daily`, `onboarding_dingpan_invite_tap`
  - QA: NS-93 notDetermined intact; VoiceOver announces honesty chip
- **Dependencies:** NS-22 ✅, NS-23 ✅, NS-24 ✅, NS-92 ✅, NS-72 ✅, NS-32 ✅, NS-50 ✅
- **New stories in Notion not in backlog:** **NS-258**, **NS-259** appended
- **Current story:** NS-108
- **Notion status:** NS-108 → In progress
- **Inferred files:** BirthTimeHonesty + BirthTimeConfidenceBanner; OnboardingView/Climax; DualIdentitySummary; DailyHomeView; ChartHomeView; AnalyticsEvent/Service; XCTest + Linux smoke

---

## 2026-11-09T16:05Z — Daily sync (NS-104 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-104](https://app.notion.com/p/3c87161f1261819dae2ada5cc7f898dd) + [Stories DB](collection://3ab7161f-1261-8003-ab0f-000bb8f0ac2c)
- **Notion last edited (spec page):** 2026-08-10T07:49:09.840Z (unchanged vs backlog)
- **NS-104 page last edited:** 2026-08-26T16:03:37.878Z (unchanged)
- **NS-104 AC vs backlog:** identical — no AC text updates required
  - Trigger after first Daily value (`daily_open` / 「今日已讀」); never mid-onboarding
  - Sheet: one headline + one sentence + 邀請 / 稍後 (繁中 primary)
  - 「稍後」→ no re-show ≥7 days; max 2 soft invites before manual 合盤 visit
  - 「邀請」→ NS-90 invite (QR/link); never Contacts permission
  - ≥1 accepted friendship → never show
  - Ban ranking teaser / fear / paywall gate
  - Analytics: `hepan_soft_invite_shown`, `hepan_soft_invite_accept`, `hepan_soft_invite_dismiss`
- **Dependencies:** NS-93 ✅, NS-32 ✅, NS-78 ✅, NS-74 ✅, NS-90 ✅, NS-35 ✅
- **New stories in Notion not in backlog:** **NS-250**, **NS-251** appended
- **Current story:** NS-104
- **Notion status:** NS-104 → In progress
- **Inferred files:** HepanSoftInvite + HepanSoftInviteSheet; DailyHomeView chain after soft surfaces; MatchHomeView pending invite composer; AnalyticsEvent/Service; XCTest + Linux smoke

---

## 2026-11-07T16:05Z — Daily sync (NS-102 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-102](https://app.notion.com/p/3c77161f12618174ac60f8b5db416972) + [Stories DB](collection://3ab7161f-1261-8003-ab0f-000bb8f0ac2c)
- **Notion last edited (spec page):** 2026-08-10T07:49:09.840Z (unchanged vs backlog)
- **NS-102 page last edited:** 2026-08-25T16:06:13.257Z (unchanged)
- **NS-102 AC vs backlog:** identical — no AC text updates required
  - Control label 「何以如此」 (never 「揭開命運」 / fear cliffhangers)
  - Expand ≤2 grounding lines: 日主×今日干支 + 命宮/流日 palace cue; each ≤1–2 sentences
  - Reuse NS-73/74/32 fields — no new engine; missing field → hide line
  - No 四柱 / 十二宮 jargon dump; optional Chart hop secondary
  - Ban list: 大凶 / medical-financial / “再不看會…” / paywall-before-provenance
  - Free tier: provenance readable (no blur teaser)
  - Analytics: `daily_provenance_open`, `daily_provenance_bazi_view`, `daily_provenance_ziwei_view`
  - Collapsed by default (preserves NS-99 skim)
- **Dependencies:** NS-32 ✅, NS-74 ✅, NS-40 ✅, NS-75 ✅, NS-99 ✅, NS-63 ✅, NS-95 ✅, NS-50 ✅
- **New stories in Notion not in backlog:** **NS-246**, **NS-247** appended
- **Current story:** NS-102
- **Notion status:** NS-102 → In progress
- **Inferred files:** DailyProvenance + DailyProvenanceView; DailyHomeView below-fold wire; AnalyticsEvent/Service; XCTest + Linux smoke

---

## 2026-11-06T16:10Z — Daily sync (NS-101 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-101](https://app.notion.com/p/3c57161f126181e68140f1ab4b6160c8) + [Stories DB](collection://3ab7161f-1261-8003-ab0f-000bb8f0ac2c)
- **Notion last edited (spec page):** 2026-08-10T07:49:09.840Z (unchanged vs backlog)
- **NS-101 page last edited:** 2026-08-23T16:04:22.795Z (unchanged)
- **NS-101 AC vs backlog:** identical — no AC text updates required
  - Single content source: push body = 「今日一句」 (NS-99 lead) or ≤50-char faithful truncate
  - Title/subtitle: brand or soft 日主 identity — not a second claim
  - Hard bans: paywall / trial / 升級 / unlock / open to see / streak guilt / medical-financial / 大凶
  - Deep-link opens 每日; respects NS-98 glance; never paywall-before-daily
  - Remote (NS-34) + local (NS-75) share PushPayloadBuilder / push_payload contract
  - Extend NS-61 sample library ≥10 push-ready agency lines; CI fails on banned phrases
  - Analytics: `push_tapped` → `daily_open` with `payload_source=jin_yi_ju`
- **Dependencies:** NS-61 ✅, NS-75 ✅, NS-34 ✅, NS-99 ✅, NS-40 ✅, NS-51 ✅, NS-50 ✅
- **New stories in Notion not in backlog:** **NS-244**, **NS-245** appended
- **Current story:** NS-101
- **Notion status:** NS-101 → In progress
- **Inferred files:** push_payload.py + PushPayloadBuilder; DailyGuidanceLibrary/scheduler wire; AppDelegate tap → Daily; analytics; approved_daily_lines +10; XCTest + Linux smoke

---

## 2026-11-05T16:05Z — Daily sync (NS-100 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-100](https://app.notion.com/p/3c57161f126181c4869ed6673aa5eaa3) + [Stories DB](collection://3ab7161f-1261-8003-ab0f-000bb8f0ac2c)
- **Notion last edited (spec page):** 2026-08-10T07:49:09.840Z (unchanged vs backlog)
- **NS-100 page last edited:** 2026-08-23T16:04:22.795Z (unchanged)
- **NS-100 AC vs backlog:** identical — no AC text updates required
  - Ritual-done = `daily_open` today OR 「今日已讀」(NS-78)
  - Cancel today's pending local morning only (not future days / not evening)
  - Remote morning re-checks eligibility at send; skip if ritual-done in user TZ
  - Foreground at fire → suppress redundant morning banner
  - Silent suppress — no shame / streak / FOMO substitute
  - Evening wind-down independent
  - Analytics: `push_morning_suppressed_already_done`, `push_morning_suppressed_foreground`, `push_morning_sent`
  - Precedence: Pause → mute → quiet hours → already-done → send
- **Dependencies:** NS-34 ✅, NS-75 ✅, NS-61 ✅, NS-87 ✅, NS-78 ✅, NS-50 ✅, NS-70 ✅
- **New stories in Notion not in backlog:** **NS-242**, **NS-243** appended
- **Current story:** NS-100
- **Notion status:** NS-100 → In progress
- **Inferred files:** MorningPushSuppression + DailyReminderScheduler cancel; willPresent foreground suppress; POST /push/ritual-done; push_cadence already_done; analytics; XCTest + Linux smoke

---

## 2026-11-04T16:10Z — Daily sync (NS-99 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-99](https://app.notion.com/p/3c47161f126181bea70ecbaf19fb8a9a) + [Stories DB](collection://3ab7161f-1261-8003-ab0f-000bb8f0ac2c)
- **Notion last edited (spec page):** 2026-08-10T07:49:09.840Z (unchanged vs backlog)
- **NS-99 page last edited:** 2026-08-22T16:03:43.405Z (unchanged)
- **NS-99 AC vs backlog:** identical — no AC text updates required
  - Unread Daily first viewport: brand chrome + 日主·命宮 + one guidance sentence + ≤1-line support
  - Scores (NS-88) / 宜忌 (NS-89) below first fold; no casino meters in hero
  - Dual peek 「八字 · 紫微」 reveals two short clauses without leaving Daily
  - Path to NS-78 「今日已讀」 obvious in skim
  - Spec §4.2 agency tone; never 大凶/FOMO; never paywall-before-sentence
  - Analytics: `daily_first_viewport_impression`, `dual_peek_tap`, `time_to_first_guidance_ms`
  - Empty/loading: calm skeleton for identity + one line
- **Dependencies:** NS-32 ✅, NS-74 ✅, NS-40 ✅, NS-75 ✅, NS-63 ✅, NS-88 ✅, NS-89 ✅, NS-78 ✅, NS-50 ✅, NS-95 ✅
- **New stories in Notion not in backlog:** none (latest still NS-240/NS-241 from 2026-11-03)
- **Current story:** NS-99
- **Notion status:** NS-99 → In progress
- **Inferred files:** MorningLead model + MorningLeadView; DailyHomeView hero skim + depthBelowFold; AnalyticsEvent/Service; XCTest + Linux smoke

---

## 2026-11-02T16:05Z — Daily sync (NS-97 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-97](https://app.notion.com/p/3c37161f126181508e0de60fa499eff8) + [Stories DB](collection://3ab7161f-1261-8003-ab0f-000bb8f0ac2c)
- **Notion last edited (spec page):** 2026-08-10T07:49:09.840Z (unchanged vs backlog)
- **NS-97 page last edited:** 2026-08-21T16:04:33.881Z (unchanged)
- **NS-97 AC vs backlog:** identical — no AC text updates required
  - Trigger once after first 「今日已讀」 while NS-66 evening OFF; never mid-read; skip if already enabled
  - Calm sheet: 「今晚想輕輕回顧嗎？」 + ≤1 sentence + 「開啟今晚回顧」 / 「不用了」
  - Accept → NS-66 ON + optional hour outside quiet hours; no OS permission dialog
  - Decline → no guilt; at most one auto-retry ≥7 days later
  - Evening cold-open (19–22) lands Daily/wind-down when enabled; deep links still win
  - Evening notification stays NS-66 opt-in + NS-61 daily cap
  - 繁中/EN reflective copy; ban sleep-anxiety / skip-guilt
  - Analytics: `evening_soft_enable_shown`, `evening_soft_enable_accept`, `evening_soft_enable_decline`, `evening_cold_open`
- **Dependencies:** NS-66 ✅, NS-78 ✅, NS-61 ✅, NS-77 ✅, NS-50 ✅
- **New stories in Notion not in backlog:** **NS-236**, **NS-237** appended
- **Current story:** NS-97
- **Notion status:** NS-97 → In progress
- **Inferred files:** EveningSoftEnable model + sheet; DailyHomeView post-ritual wire; ColdOpenDaypartPolicy evening branch; AnalyticsEvent/Service; XCTest + Linux smoke

---

## 2026-10-30T16:05Z — Daily sync (NS-94 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-94](https://app.notion.com/p/3c17161f12618116bda4f8bbcd1c141e) + [Stories DB](collection://3ab7161f-1261-8003-ab0f-000bb8f0ac2c)
- **Notion last edited (spec page):** 2026-08-10T07:49:09.840Z (unchanged vs backlog)
- **NS-94 page last edited:** 2026-08-19T16:07:14.742Z (unchanged)
- **NS-94 AC vs backlog:** identical — no AC text updates required
  - First-run Explore (`explore_lessons_completed == 0`) dedicated landing — not glossary index / trending feed
  - Identity 日主·命宮 + 「從你的盤開始」 + ≤1 sentence + CTA 「學這一小步」 → NS-68 suggested module
  - Secondary 「稍後再說」 → calm stub; no streak/guilt
  - Populated: one suggested next + completed list; max one unlock/day (NS-68)
  - 繁中/EN · 水墨 · no casino progress rings as hero
  - Analytics: `explore_first_open`, `explore_landing_cta`, `explore_landing_dismiss`
  - Banned: infinite feed, FOMO others learned, leaderboards, superstition marketplace cards
- **Dependencies:** NS-25 ✅, NS-68 ✅, NS-63 ✅, NS-47 ✅
- **New stories in Notion not in backlog:** **NS-230**, **NS-231**, **NS-232**, **NS-233** appended
- **Current story:** NS-94
- **Notion status:** NS-94 → In progress
- **Inferred files:** ExploreLanding model + ExploreLandingView; ExploreHomeView gate; analytics; XCTest + Linux smoke


## 2026-10-29T16:05Z — Daily sync (NS-93 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-93](https://app.notion.com/p/3c07161f1261814b8b85f77faabfec79) + [Stories DB](collection://3ab7161f-1261-8003-ab0f-000bb8f0ac2c)
- **Notion last edited (spec page):** 2026-08-10T07:49:09.840Z (unchanged vs backlog `notion_spec_last_edited`)
- **NS-93 page last edited:** 2026-08-18T16:02:22.921Z (unchanged)
- **NS-93 AC vs backlog:** identical — no AC text updates required
  - No `requestAuthorization` during onboarding (incl. post-reveal)
  - NS-34 mid-onboarding OS ask timing superseded → NS-86 soft-ask
  - Optional friends teaser; 「有空再邀請」; never FOMO 「朋友都在等你」
  - Contacts never auto-requested in onboarding (align NS-90)
  - In-app 「明天提醒我」 interest only (no OS dialog)
  - Analytics: `onboarding_friends_skipped`, `onboarding_friends_started`, `onboarding_os_permission_blocked`
  - QA checklist: cold install → complete onboarding → still `notDetermined`
- **Dependencies:** NS-22/24/92/86/34/35/90/50 all ✅ in tracker
- **New stories in Notion not in backlog:** none (NS-226…229 already present; Notion Story ID 230 = NS-229 name already synced)
- **Current story:** NS-93
- **Notion status:** NS-93 → In progress
- **Inferred files:** OnboardingFriendsTeaser + sheet; OnboardingView optional teaser; analytics; NS-34 timing doc; XCTest + Linux smoke

## 2026-10-27T16:02Z — Daily sync (NS-91 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-91](https://app.notion.com/p/3bb7161f1261819a805ff981628ace5c) + [Stories DB](collection://3ab7161f-1261-8003-ab0f-000bb8f0ac2c)
- **Notion last edited (spec page):** 2026-08-10T07:49:09.840Z (unchanged vs backlog)
- **NS-91 page last edited:** 2026-08-13T16:30:13.799Z (unchanged)
- **NS-91 AC vs backlog:** identical — no AC text updates required
  - Segmented lens: 友情 (default) / 愛情 / 事業夥伴
  - Same-session switch updates headline, factor emphasis, 「今日可聊」 (NS-67)
  - Non-judgmental copy; ban 不合婚 / 大凶 / 不宜往來; prefer 相處節奏 / 可練習的溝通
  - Home / empty / push never rank by romance score
  - Analytics: `hepan_lens_view`, `hepan_lens_switch` with lens value
  - 繁中 primary; EN secondary optional
- **New stories in Notion not in backlog:** **NS-224**, **NS-225** appended (App Switcher privacy face; offline Stage-A from NS-73)
- **Current story:** NS-91 (depends_on NS-35 ✅ NS-36 ✅ NS-67 ✅ NS-40 ✅)
- **Notion status:** NS-91 → In progress
- **Inferred files:** HepanRelationshipLens + control; MatchHomeView lens UX; prompt retarget; analytics; XCTest + Linux smoke

## 2026-10-26T16:00Z — Daily sync (NS-90 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-90](https://app.notion.com/p/3bb7161f126181bbba4be985ec8e8c70) + [Stories DB](collection://3ab7161f-1261-8003-ab0f-000bb8f0ac2c)
- **Notion last edited (spec page):** 2026-08-10T07:49:09.840Z (unchanged vs backlog)
- **NS-90 AC vs backlog:** identical — no AC updates required
- **New stories in Notion not in backlog:** **NS-222**, **NS-223** appended (Welcome duration honesty; generate-failure recovery)
- **Current story:** NS-90 (depends_on NS-35 ✅ NS-03 ✅ NS-36 ✅ NS-22 ✅ NS-23 ✅)
- **Notion status:** NS-90 → In progress
- **Inferred files:** friendships invite token service + Match empty-state CTA + analytics events

## 2026-10-25T16:04Z — Daily sync (NS-89 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-89](https://app.notion.com/p/3ba7161f126181339782fb4d9592fa55) + Stories DB
- **Notion last edited (spec page):** 2026-08-10T07:49:09.840Z (unchanged vs last run)
- **NS-89 page last edited:** 2026-08-12T16:26:23.754Z (unchanged)
- **NS-89 AC vs backlog:** identical — no AC text updates required
  - Surface 「今日可選」+「今日緩一緩」; no 大吉/大凶 badges
  - Hard cap ≤2 per column; empty allowed
  - Short verb phrases; optional why-line 日主 × 流日 (NS-73)
  - Ban: medical/finance/ultimatum/death/FOMO/開運 upsell
  - No failed UI for 緩一緩; 「今日已讀」 independent (NS-78)
  - Free: both columns; never paywall 忌 as fear teaser
  - Unified agency list when dual-system merges (not two 宜忌 walls)
- **Files inferred (backlog `files` was empty):** DailyAgencyOption mapper + DailyAgencyOptionsView; DailyHomeView replace 宜/忌; widget crumb; analytics `daily_agency_tap`; XCTest + Linux smoke
- **New stories in Notion not in backlog:** **NS-220**, **NS-221** appended (created 2026-10-24)
- **Current story:** NS-89 (depends_on NS-74 ✅ NS-73 ✅ NS-32 ✅ NS-40 ✅ NS-78 ✅ NS-51 ✅)
- **Notion status:** NS-89 → In progress

## 2026-10-24T16:05Z — Daily sync (NS-88 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-88](https://app.notion.com/p/3ba7161f126181db8178f7aa4e8283fb) + Stories DB
- **Notion last edited (spec page):** 2026-08-10T07:49:09.840Z (unchanged vs last run)
- **NS-88 page last edited:** 2026-08-12T16:26:00.256Z (unchanged)
- **NS-88 AC vs backlog:** identical — no AC text updates required
  - Meter labels 事業/感情/體力/心情 (document vs Spec 財運/健康)
  - Visual: ink/金 bands — no red-flash danger / neon / casino motion
  - VoiceOver agency language (e.g. 「感情 · 今日宜緩」)
  - One focus domain from engine focus tag; others quieter
  - Tap → why-line 日主 × 流日; no paywall on free focus
  - Free: ≥1 readable domain; soft Premium hint — never fear blur
  - Copy ban: no 大吉/大凶, medical/financial guarantees, FOMO
  - Analytics: `daily_score_tap`, `daily_score_focus_view` (no score-anxiety events)
- **Files inferred (backlog `files` was empty):** DailyWeatherScore mapper + DailyWeatherScoreStrip; DailyHomeView replace casino pager; analytics; XCTest + Linux smoke
- **New stories in Notion not in backlog:** none (newest still NS-218–219 from 2026-10-23)
- **Current story:** NS-88 (depends_on NS-74 ✅ NS-73 ✅ NS-32 ✅ NS-40 ✅ NS-78 ✅ NS-42 ✅ NS-51 ✅)
- **Notion status:** NS-88 → In progress

## 2026-10-23T16:05Z — Daily sync (NS-87 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-87](https://app.notion.com/p/3b87161f126181858c7eef37458b5785) + Stories DB
- **Notion last edited (spec page):** 2026-08-10T07:49:09.840Z (unchanged vs last run)
- **NS-87 page last edited:** 2026-08-10T16:06:57.584Z (unchanged)
- **NS-87 AC vs backlog:** refreshed to match Notion acceptance wording (ritual clock / quiet-hours clamp / analytics / invitation copy)
- **Files inferred (backlog `files` was empty):** PushCadenceSettings morning clock + DailyReminderScheduler; Profile 「晨間提醒時間」 picker; push prefs API `morning_send_time`; analytics `push_send_time_set` / `push_scheduled_at`; XCTest + Linux smoke
- **New stories in Notion not in backlog:** **NS-218**, **NS-219** appended
- **Current story:** NS-87 (depends_on NS-61 ✅ NS-75 ✅ NS-86 ✅)
- **Notion status:** NS-87 → In progress

## 2026-10-22T16:05Z — Daily sync (NS-86 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-86](https://app.notion.com/p/3b87161f12618117b02fc4eb915a3075) + Stories DB
- **Notion last edited (spec page):** 2026-08-10T07:49:09.840Z (unchanged vs last run)
- **NS-86 page last edited:** 2026-08-10T16:06:57.584Z (unchanged)
- **NS-86 AC vs backlog:** identical — no AC text updates required
  - Never `requestAuthorization` on cold launch / before first guidance or identity value
  - Soft-ask UI 繁中; mock lock-screen; CTA 「開啟晨間提醒」; secondary 「稍後」
  - Allow → OS dialog only; Later leaves `notDetermined`; ≤2 autoshows; ≥3 days spacing
  - OS denied → no soft-ask; Settings deep-link only on intentional Profile toggle
  - Copy: one calm morning line + mute — no FOMO/streak/paywall
  - Analytics: `soft_ask_shown` / `accepted` / `deferred`, `os_permission_granted` / `denied`, `settings_recovery_opened`
  - QA: bilingual; VoiceOver; Reduce Motion
- **Files inferred (backlog `files` was empty):** `NotificationPermissionCoordinator` + `NotificationSoftAskSheet`; DailyHomeView / OnboardingView / ProfileView wiring; analytics; XCTest + Linux smoke
- **New stories in Notion not in backlog:** **NS-214**, **NS-215**, **NS-216**, **NS-217** appended
- **Current story:** NS-86 (depends_on NS-34 ✅ NS-75 ✅)
- **Notion status:** NS-86 → In progress

## 2026-10-21T16:05Z — Daily sync (NS-79 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-79](https://app.notion.com/p/3b87161f12618187b7d4d9ac8d62679a) + [Fly brief](https://app.notion.com/p/3b87161f12618141a059cec5382dc04e) + Stories DB
- **Notion last edited (spec page):** 2026-08-10T07:49:09.840Z (unchanged vs last run)
- **NS-79 page last edited:** 2026-08-10T03:14:06.313Z (unchanged)
- **NS-79 AC vs backlog:** identical — no AC text updates required
  - `backend/fly.toml` + Dockerfile deployable (sin, scale-to-zero)
  - Docs: `backend/FLY.md`, deploy script
  - `fly deploy` succeeds; `GET /health` 200 on `*.fly.dev` (owner Mac + `fly auth login` — cloud agent has no Fly token)
  - `POST /charts/generate` works without Postgres
  - iOS Release/Staging → Fly URL (or custom domain after certs)
  - No always-on Postgres/Redis on Fly for Tier 1
- **Files inferred (backlog `files` was empty):** fly.toml / FLY.md / fly_deploy.sh / Dockerfile env; chart_cache empty-REDIS skip; env.fly.example; Release+Staging xcconfig (already pointed); `test_fly_deploy_ns79.py`
- **New stories in Notion not in backlog:** none (newest still NS-210–213 from 2026-10-20)
- **Current story:** NS-79 (depends_on NS-20 ✅)
- **Notion status:** NS-79 → In progress
- **Ops note:** `northstar-api.fly.dev` TLS answers but `/health` hung from this VM (no `FLY_API_TOKEN`). Owner should run `backend/scripts/fly_deploy.sh` once after `fly auth login`.

## 2026-10-20T16:05Z — Daily sync (NS-78 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-78](https://app.notion.com/p/3b77161f126181faaa98ce897d2ac27b) + Stories DB
- **Notion last edited (spec page):** 2026-08-10T07:49:09.840Z (unchanged vs last run)
- **NS-78 page last edited:** 2026-08-09T16:01:54.314Z (unchanged)
- **NS-78 AC vs backlog:** identical — no AC text updates required
  - Minimal complete: identity visible + primary insight seen + (check-in OR explicit 「今日已讀」)
  - Soft ink-fade done banner 「今日指引已收到。去過你的一天吧。」 / EN secondary
  - No streak / day X / broken-flame / shame
  - Local-day scoped; resets after midnight
  - Max 1 secondary nudge after complete
  - Analytics: `morning_ritual_complete` with `duration_sec`, `used_explicit_done`
  - Works offline with NS-73/74 content path
- **Files inferred (backlog `files` was empty):** MorningRitualComplete + Footer; DailyHomeView wiring; analytics; XCTest + Linux smoke
- **New stories in Notion not in backlog:** **NS-210**, **NS-211**, **NS-212**, **NS-213** appended
- **Current story:** NS-78 (depends_on NS-32 ✅ NS-74 ✅ NS-60 ✅)
- **Notion status:** NS-78 → In progress
## 2026-10-19T16:05Z — Daily sync (NS-77 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-77](https://app.notion.com/p/3b77161f126181cc8ee6cb5fbaaab7d2) + Stories DB
- **Notion last edited (spec page):** 2026-08-10T07:49:09.840Z (unchanged vs last run)
- **NS-77 page last edited:** 2026-08-09T16:01:54.314Z (unchanged)
- **NS-77 AC vs backlog:** identical — no AC text updates required
  - Cold/warm open without deep-link → morning window (~05:00–11:00) lands on 每日
  - Outside morning window: do not forcibly override last-selected tab
  - Notification / widget / universal-link destinations win over daypart default
  - First paint: identity line + today's guidance headline in one viewport
  - Analytics: `cold_open_landed_daily` with `daypart`, `via_notification=false`
  - Optional setting 「早晨開啟時先看每日」 default ON
- **Files inferred (backlog `files` was empty):** ColdOpenDaypartPolicy + RootView/AppNavigationStore wiring; Profile toggle; analytics; XCTest + Linux smoke
- **New stories in Notion not in backlog:** **NS-208**, **NS-209** appended
- **Current story:** NS-77 (depends_on NS-25 ✅ NS-32 ✅ NS-74 ✅)
- **Notion status:** NS-77 → In progress

## 2026-10-18T16:05Z — Daily sync (NS-71 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-71](https://app.notion.com/p/3b67161f1261814da634c83f4f536c25) + Stories DB
- **Notion last edited (spec page):** 2026-08-10T07:49:09.840Z (unchanged vs last run)
- **NS-71 page last edited:** 2026-08-08T16:03:26.150Z (unchanged)
- **NS-71 AC vs backlog:** identical — no AC text updates required
  - Detect long gap: no `daily_open` for ≥14 days (configurable; distinct from NS-65)
  - Episodic sheet once per return: identity + warm 繁中 welcome + CTA → today's Daily
  - Omit multi-day catch-up bullets for long gaps
  - No broken-streak UI / missed-days red chrome / paywall-first
  - Optional secondary: last-available daily card only
  - Pause (NS-70) ended + silence ≥14 → prefer this path
  - Analytics: `long_gap_reentry_shown`, `long_gap_reentry_continue`
  - Tone: modern, slightly philosophical; agency; no fear FOMO
- **Files inferred (backlog `files` was empty):** ReentryPolicy + LongGapReentry + sheet; RootView routing; analytics; WelcomeBackModel comment; XCTest + Linux smoke
- **New stories in Notion not in backlog:** **NS-206**, **NS-207** appended
- **Current story:** NS-71 (depends_on NS-32 ✅ NS-50 ✅)
- **Notion status:** NS-71 → In progress

## 2026-10-17T16:05Z — Daily sync (NS-70 run)


- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-70](https://app.notion.com/p/3b67161f1261818a8041ea5e0194667a) + Stories DB
- **Notion last edited (spec page):** 2026-08-10T07:49:09.840Z (unchanged vs last run)
- **NS-70 page last edited:** 2026-08-08T16:03:26.150Z (unchanged)
- **NS-70 AC vs backlog:** identical — no AC text updates required
  - Profile: 暫停每日指引 with 3天 / 7天 / 14天 / 自訂結束日
  - Suppress morning remote + evening local while paused; no guilt pings
  - Status 「暫停至 {date}」 + 提早恢復
  - Resume → NS-65-style welcome; no broken-streak chrome
  - Widget paused state OR last calm identity line
  - Analytics: pause_started / pause_ended / pause_early_resume
  - Pause does not cancel subscription or delete chart data
- **Files inferred (backlog `files` was empty):** GuidancePause + sheet; Profile/Root/scheduler/evening/widget/analytics; backend pause_until + POST /push/pause; XCTest + Linux smoke
- **New stories in Notion not in backlog:** **NS-204**, **NS-205** appended
- **Current story:** NS-70 (depends_on NS-37 ✅ NS-61 ✅ NS-34 ✅)
- **Notion status:** NS-70 → In progress

## 2026-10-16T16:05Z — Daily sync (NS-69 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-69](https://app.notion.com/p/3b57161f126181df8d68f474bde6ec18) + Stories DB
- **Notion last edited (spec page):** 2026-08-10T07:49:09.840Z (unchanged vs last run)
- **NS-69 page last edited:** 2026-08-07T16:02:36.722Z (unchanged)
- **NS-69 AC vs backlog:** identical — no AC text updates required
  - Chart detail sheets: single secondary CTA 「了解這個概念」 for term `glossary_key`
  - Explore: 「回到我的盤」 restores prior chart mode + highlight
  - Stable glossary_key; missing content → calm stub
  - Dual nudge once: 「八字怎麼說 / 紫微怎麼說」 (not a push)
  - No automatic multi-hop
  - Analytics: `chart_to_explore`, `explore_to_chart`, `dual_explain_toggle`
- **Files inferred (backlog `files` was empty):** ChartExploreHandoff + HandoffStore; wire GlossaryLearnMoreLink / Explore / ChartHome / analytics; XCTest + Linux smoke
- **New stories in Notion not in backlog:** **NS-202**, **NS-203** appended
- **Current story:** NS-69 (depends_on NS-28 ✅ NS-29 ✅ NS-38 ✅)
- **Notion status:** NS-69 → In progress


## 2026-10-15T16:05Z — Daily sync (NS-68 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-68](https://app.notion.com/p/3b57161f126181c48ebfcd0c8ba97a7a) + Stories DB
- **Notion last edited (spec page):** 2026-08-10T07:49:09.840Z (unchanged vs last run)
- **NS-68 page last edited:** 2026-08-07T16:02:36.722Z (unchanged)
- **NS-68 AC vs backlog:** identical — no AC text updates required
  - Progressive path: 十二宮職掌 → 十四主星性格 → 日主/五行 basics → 四化 intro (fixed v1 order)
  - My-chart grounding from stored 日主 / 命宮 facts
  - ≤3 min session; 「學完了」 end; no autoplay next
  - Max one new module unlock suggestion per calendar day
  - Analytics: `explore_lesson_open`, `explore_lesson_complete`, `explore_lesson_to_chart`
  - Stub/MD content OK; does not replace NS-47 CMS
- **Files inferred (backlog `files` was empty):** `ExplorePathModule.swift` + path/lesson views; wire ExploreHomeView; analytics; XCTest + Linux smoke; `backend/app/content/explore_path/modules.json`
- **New stories in Notion not in backlog:** **NS-200**, **NS-201** appended
- **Current story:** NS-68 (depends_on NS-25 ✅)
- **Notion status:** NS-68 → In progress

## 2026-10-14T16:03Z — Daily sync (NS-67 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-67](https://app.notion.com/p/3b57161f126181b59400efcf017a77c9) + Stories DB
- **Notion last edited (spec page):** 2026-08-10T07:49:09.840Z (unchanged vs last run)
- **NS-67 page last edited:** 2026-08-07T07:42:01.384Z (unchanged)
- **NS-67 AC vs backlog:** identical — no AC text updates required
  - Compatibility detail shows 「今日可聊」 / conversation starters grounded in dual-system overlap (non-judgmental)
  - Copy avoids ranking friends as bad matches in push/home surfaces
  - Share sheet can include prompt text (optional)
  - Analytics: `hepan_prompt_view`, `hepan_prompt_share`
- **Files inferred (backlog `files` was empty):** `HepanConversationPrompt.swift` + `HepanConversationPromptCard.swift`; wire MatchHomeView compare detail; analytics helpers; XCTest + Linux smoke
- **New stories in Notion not in backlog:** none
- **Current story:** NS-67 (depends_on NS-35 ✅ NS-36 ✅ NS-40 ✅)
- **Notion status:** NS-67 → In progress

## 2026-10-13T16:10Z — Daily sync (NS-66 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-66](https://app.notion.com/p/3b57161f126181b7b9cbe91e1b8ab8c1) + Stories DB
- **Notion last edited (spec page):** 2026-08-10T07:49:09.840Z (unchanged vs last run)
- **NS-66 page last edited:** 2026-08-07T07:42:01.384Z (unchanged)
- **NS-66 AC vs backlog:** identical — no AC text updates required
  - Profile toggle: Evening wind-down (default OFF)
  - Evening card: 1 reflection question + 1 sentence tying to today's dual reading
  - Optional local notification only if toggle on and within user-chosen window
  - Counts toward NS-61 daily cap
  - Save optional private journal note locally (SwiftData) — no social share by default
- **Files inferred (backlog `files` was empty):** `EveningWindDown.swift` + `EveningJournalEntry.swift` + `EveningWindDownCard.swift`; wire Profile window picker + Daily card; extend PushCadenceSettings/DailyReminderScheduler; analytics; XCTest + Linux smoke
- **New stories in Notion not in backlog:** **NS-196**, **NS-197**, **NS-198**, **NS-199** appended
- **Current story:** NS-66 (depends_on NS-32 ✅ NS-40 ✅ NS-61 ✅ NS-37 ✅)
- **Notion status:** NS-66 → In progress

## 2026-10-12T16:05Z — Daily sync (NS-65 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-65](https://app.notion.com/p/3b57161f1261817d9823f78093690405) + Stories DB
- **Notion last edited (spec page):** 2026-08-10T07:49:09.840Z (unchanged vs last run)
- **NS-65 page last edited:** 2026-08-07T07:42:01.384Z (unchanged)
- **NS-65 AC vs backlog:** identical — no AC text updates required
  - Detect quiet period (no `daily_open` for N days, configurable default 2)
  - Show welcome-back card: short summary of today's guidance + optional "highlights since you left" (max 3 bullets)
  - No red broken-streak UI; if streak exists later, loss is soft-worded or omitted in MVP
  - One primary CTA → today's daily screen
  - Analytics: `welcome_back_shown`, `welcome_back_continue`
- **Files inferred (backlog `files` was empty):** `WelcomeBackModel.swift` + `WelcomeBackSheet.swift`; wire RootView/MainTabView; persist last `daily_open` day; analytics helpers; soften Daily streak chrome; XCTest + Linux smoke
- **New stories in Notion not in backlog:** **NS-194**, **NS-195** appended
- **Current story:** NS-65 (depends_on NS-32 ✅ NS-50 ✅)
- **Notion status:** NS-65 → In progress

## 2026-10-11T16:05Z — Daily sync (NS-64 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-64](https://app.notion.com/p/3b57161f12618197badce68bbf147025) + Stories DB
- **Notion last edited (spec page):** 2026-08-10T07:49:09.840Z (unchanged vs last run)
- **NS-64 page last edited:** 2026-08-07T07:42:01.384Z (unchanged)
- **NS-64 AC vs backlog:** identical — no AC text updates required
  - Daily surface shows one lesson card linked to today's 干支 or 流日 star
  - Lesson length ≤ ~120 繁中 characters + optional EN
  - Learn more routes to glossary stub or Explore
  - No autoplay video; finite — exactly one lesson primary CTA
  - Analytics: `daily_lesson_open`, `daily_lesson_complete`
- **Files inferred (backlog `files` was empty):** `DailyLesson.swift` + `DailyLessonCard.swift`; wire DailyHomeView; analytics helpers; XCTest + Linux smoke
- **New stories in Notion not in backlog:** **NS-192**, **NS-193** appended
- **Current story:** NS-64 (depends_on NS-32 ✅ NS-40 ✅)
- **Notion status:** NS-64 → In progress

## 2026-10-10T16:05Z — Daily sync (NS-63 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-63](https://app.notion.com/p/3b57161f126181aeb1b5f284f4026206) + Stories DB
- **Notion last edited (spec page):** 2026-08-10T07:49:09.840Z (unchanged vs last run)
- **NS-63 page last edited:** 2026-08-07T07:42:01.384Z (unchanged)
- **NS-63 AC vs backlog:** identical — no AC text updates required
  - Greeting component reusable on Home, Daily, Profile
  - Format example: 「早安，壬水 · 紫微天府」 with daypart variants
  - Falls back gracefully if only one system chart ready
  - Motion: subtle ink-fade, no spammy animation loops
  - Localization keys for 繁中 / EN
- **Files inferred (backlog `files` was empty):** `IdentityGreeting.swift` + `IdentityGreetingView.swift`; wire ChartHome / DailyHome / Profile; XCTest + Linux smoke
- **New stories in Notion not in backlog:** **NS-190**, **NS-191** appended
- **Current story:** NS-63 (depends_on NS-26 ✅)
- **Notion status:** NS-63 → In progress

## 2026-10-09T16:05Z — Daily sync (NS-62 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-62](https://app.notion.com/p/3b57161f126181c987ffd3e4631b7db9) + Stories DB
- **Notion last edited (spec page):** 2026-08-10T07:49:09.840Z (unchanged vs last run)
- **NS-62 page last edited:** 2026-08-07T07:42:01.384Z (unchanged)
- **NS-62 AC vs backlog:** identical — no AC text updates required
  - iOS WidgetKit small + medium: identity (日主·命宮) + today's AI one-liner (or 宜忌 headline)
  - Deep link to daily fortune screen
  - Updates at least once/day after daily batch; graceful stale state
  - Respects free/premium rules for which score categories show
  - Analytics: `widget_tap`
- **Files inferred (backlog `files` was empty):** WidgetKit extension + App Group payload/store/score policy/publisher; host Daily publish + deep-link analytics; XCTest + Linux smoke
- **New stories in Notion not in backlog:** **NS-188**, **NS-189** appended
- **Current story:** NS-62 (depends_on NS-32 ✅ NS-33 ✅ NS-42 ✅)
- **Notion status:** NS-62 → In progress

## 2026-10-08T16:05Z — Daily sync (NS-61 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-61](https://app.notion.com/p/3b57161f1261815f9a9bcc48ce395138) + Stories DB
- **Notion last edited (spec page):** 2026-08-10T07:49:09.840Z (unchanged vs last run)
- **NS-61 page last edited:** 2026-08-07T07:42:01.384Z (unchanged)
- **NS-61 AC vs backlog:** identical — no AC text updates required
  - Default: 1 morning push/day; hard cap ≤2/day unless user opts into evening wind-down
  - Quiet hours setting (default e.g. 22:00–07:00 local)
  - Copy rules: agency language; ban fatalism / medical claims / miss-and-suffer FOMO
  - One-tap mute for 24h and mute for 7 days from notification actions
  - QA sample library of 20 approved lines (extends NS-40)
  - Analytics: `push_mute_24h`, `push_opt_out` reasons if available
- **Files inferred (backlog `files` was empty):** `push_cadence.py`, `push_dispatch.py`, `push_copy.py`, `safety.py`, `approved_daily_lines.json`, push API/schemas/tasks, `PushCadenceSettings.swift`, PushNotificationService / DailyReminderScheduler / ProfileView / analytics, XCTest + Linux smoke tests
- **New stories in Notion not in backlog:** **NS-186**, **NS-187** appended
- **Current story:** NS-61 (depends_on NS-34 ✅ NS-40 ✅ NS-37 ✅ NS-51 ✅)
- **Notion status:** NS-61 → In progress

## 2026-10-07T16:05Z — Daily sync (NS-60 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-60](https://app.notion.com/p/3b57161f1261810eaf84f8ccac11c539) + Stories DB
- **Notion last edited (spec page):** 2026-08-10T07:49:09.840Z (unchanged vs last run)
- **NS-60 page last edited:** 2026-08-07T07:42:01.384Z (unchanged)
- **NS-60 AC vs backlog:** identical — no AC text updates required
  - Home (or first surface after launch) shows a primary CTA: today's guidance / 今日指引
  - CTA deep-links to NS-32 daily fortune content when available
  - Shows 日主 · 命宮主星 identity chip near the CTA
  - Loading / empty / error states are calm and bilingual-ready
  - Analytics: `morning_ritual_tap` event (ties to NS-50)
- **Files inferred (backlog `files` was empty):** `MorningRitualState.swift`, `MorningRitualCTA.swift`, `ChartHomeView.swift`, analytics event/service, XCTest + Linux smoke tests
- **New stories in Notion not in backlog:** none (highest Name still NS-185)
- **Current story:** NS-60 (depends_on NS-25 ✅ NS-32 ✅ NS-50 ✅)
- **Notion status:** NS-60 → In progress

## 2026-10-06T16:20Z — Daily sync (NS-59 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-59](https://app.notion.com/p/3b57161f126180dabe33ec86f3c14713) + Stories DB
- **Notion last edited (spec page):** 2026-08-10T07:49:09.840Z (unchanged vs last run)
- **NS-59 page last edited:** 2026-08-07T01:52:24.809Z (unchanged)
- **NS-59 AC vs backlog:** identical — no AC text updates required
  - Capture AGENTS.md architecture principles for 北辰 automation context
  - Prefer simplest end-to-end implementation; no speculative abstractions
  - Remove obsolete paths instead of compatibility layers when replacing behavior
  - Prefer established project dependencies before new packages
- **Files inferred (backlog `files` was empty):** `AGENTS.md`, `.cursor/rules/project.mdc`, `backend/tests/test_agents_skills_ns59.py`
- **New stories in Notion not in backlog:** **NS-182**, **NS-183**, **NS-184**, **NS-185** appended
- **Current story:** NS-59 (depends_on: none)
- **Notion status:** NS-59 → In progress

## 2026-10-05T16:00Z — Daily sync (NS-58 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-58](https://app.notion.com/p/3ad7161f126181ffbd4fcc1c24acd551) + [Jordan Matrix of Domains](https://app.notion.com/p/3ad7161f126181339e53cdc017d806e0) + Stories DB
- **Notion last edited (spec page):** 2026-08-10T07:49:09.840Z (unchanged vs last run)
- **NS-58 page last edited:** 2026-07-30T09:16:46.303Z (unchanged)
- **NS-58 AC vs backlog:** identical — no AC updates required
  - LLM parses ZWDS JSON (palaces, stars, alerts, time_layers) successfully
  - Translates vulnerabilities (e.g. Di Jie in Career) into concrete defensive/offensive maneuvers
  - Response formatted for SwiftUI cards (palace, severity, actions[])
  - Eval fixture: Jordan Career/地劫 case
  - Prompt forbids recomputing star placements
- **Technical tasks:** Domain-strategist prompt + response schema (API route deferred — backlog `files` limited to agent + tests; park HTTP in ideas.md)
- **New stories in Notion not in backlog:** **NS-180**, **NS-181** appended
- **Current story:** NS-58 (depends_on NS-19 ✅ NS-38 ✅ NS-57 ✅)
- **Notion status:** NS-58 → In progress

## 2026-10-04T16:03Z — Daily sync (NS-57 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-57](https://app.notion.com/p/3ad7161f126181a48471e1aad1682460) + Stories DB
- **Notion last edited (spec page):** 2026-08-10T07:49:09.840Z (unchanged vs last run)
- **NS-57 page last edited:** 2026-07-30T09:16:46.303Z (unchanged)
- **NS-57 AC vs backlog:** identical — no AC updates required
  - Major + minor stars distributed from lunar parameters
  - JSON details all 12 palaces and occupying stars (id, class, brightness, tags)
  - Includes malefics used in alerts (地劫, 地空, etc.)
  - Deterministic: same inputs → identical JSON
  - ≥24 full-chart snapshot tests
- **Technical tasks:** `stars.py` distribution pipeline + snapshot tests (Pydantic schema deferred — dataclass JSON contract in module; fixtures reuse `ziwei_full_chart_snapshots.json`)
- **New stories in Notion not in backlog:** **NS-178**, **NS-179** appended
- **Current story:** NS-57 (depends_on NS-14 ✅ NS-15 ✅ NS-16 ✅ NS-17 ✅ NS-18 ✅ NS-56 ✅)
- **Notion status:** NS-57 → In progress

## 2026-10-03T16:02Z — Daily sync (NS-56 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-56](https://app.notion.com/p/3ad7161f126181e98890f52de2657338) + [Jordan Matrix of Domains](https://app.notion.com/p/3ad7161f126181339e53cdc017d806e0)
- **Notion last edited (spec page):** 2026-08-10T07:49:09.840Z (unchanged vs last run)
- **NS-56 page last edited:** 2026-07-30T09:16:46.303Z (unchanged)
- **NS-56 AC vs backlog:** identical — no AC updates required
  - Accurately converts TST → Lunar date (閏月-safe)
  - Anchors Destiny Palace (命宮) index 0–11
  - Populates remaining 11 life domains in correct sequence (兄弟…父母)
  - Writes `ming_gong_position` on charts
  - Golden tests vs reference 排盤 apps
- **Technical tasks:** `palaces.py` + Palace enum/domain labels + expose via chart generate path (within files list)
- **New stories in Notion not in backlog:** **NS-176**, **NS-177** appended
- **Current story:** NS-56 (depends_on NS-05 ✅ NS-13 ✅ NS-53 ✅)
- **Notion status:** NS-56 → In progress

## 2026-10-02T16:05Z — Daily sync (NS-55 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-55](https://app.notion.com/p/3ad7161f126181bdac36f62f65f87309) + [Alex Bazi load-balancing brief](https://app.notion.com/p/3ad7161f12618179aa46da795917aa96) + Story board dual-engine slice
- **Notion last edited (spec page):** 2026-08-10T07:49:09.840Z (unchanged vs last run)
- **NS-55 page last edited:** 2026-07-30T09:16:46.303Z (unchanged)
- **NS-55 AC vs backlog:** identical — no AC updates required
  - System prompt forbids recalculating 干支 / 五行 math
  - Translates imbalances (e.g. Heavy Fire, Needs Water) into modern career + routine actions
  - Output structured for SwiftUI (title, levers[], disclaimers)
  - Safety filter: no death/illness/fear language
  - Eval set includes Alex Fire/Water fixture
- **Notion technical tasks (API route):** noted — backlog `files` limited to agent module + tests; HTTP wire deferred unless files list expands
- **New stories in Notion not in backlog:** none detected on Product Spec / Story board / NS-55 page
- **Current story:** NS-55 (depends_on NS-39 ✅ NS-40 ✅ NS-54 ✅)
- **Notion status:** NS-55 → In progress

## 2026-10-01T16:20Z — Daily sync (NS-54 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-54](https://app.notion.com/p/3ad7161f126181098153ca7bf1ea6923) + Product Spec §2.1 / §5.4 八字 elemental load
- **Notion last edited (spec page):** 2026-08-10T07:49:09.840Z (unchanged vs last run)
- **NS-54 AC vs backlog:** identical — no AC updates required
  - TST maps to Heavenly Stems / Earthly Branches via 節氣-accurate month pillars
  - Emits strictly typed JSON: Day Master, four pillars, elemental weights, imbalance flags
  - Schema matches product-doc mock (`day_master`, `five_elements`, `imbalance`)
  - Persists under `charts.chart_json.bazi` (NS-03 shape)
  - Unit + golden chart tests (≥20 cases)
- **New stories in Notion not in backlog:** **NS-172**, **NS-173**, **NS-174**, **NS-175** appended
- **Files list for NS-54:** as backlog (`matrix.py`, `models/schemas/bazi.py`, `test_bazi_matrix.py`) + schemas package `__init__.py`
- **Current story:** NS-54 (depends_on NS-06/08/09/10 ✅)
- **Notion status:** NS-54 → In progress

## 2026-09-30T16:20Z — Daily sync (NS-53 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-53](https://app.notion.com/p/3ad7161f1261810a9d69df1db4868b92) + Product Spec §3.1 / §5.3–5.4 真太陽時
- **Notion last edited (spec page):** 2026-08-10T07:49:09.840Z (unchanged vs last run)
- **NS-53 AC vs backlog:** identical — no AC updates required
  - API accepts civil datetime + IANA timezone + lat/lng
  - Calculation applies longitude offset + Equation of Time
  - Response returns exact TST ISO datetime + offset minutes + whether 時辰 changed
  - Golden tests for HK / SG / TW cities (Alex-class −23m cases)
  - OpenAPI schema published; no separate deployable service
- **New stories in Notion not in backlog:** none (queried Stories DB NS-17x/NS-18x; empty beyond NS-171)
- **Files list for NS-53:** adapted to repo layout (`app/api/` not `routers/`; `backend/tests/` for API) + schemas + router wire
- **Current story:** NS-53 (depends_on NS-07 ✅)
- **Notion status:** NS-53 → In progress

## 2026-09-29T16:20Z — Daily sync (NS-52 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-52](https://app.notion.com/p/3ab7161f12618156a51df5ddb4bd9365) + Product Spec §2.4 / §3.3 Explore 易經占卜 · §7 Phase 3
- **Notion last edited (spec page):** 2026-08-10T07:49:09.840Z (unchanged vs last run)
- **NS-52 AC vs backlog:** identical — no AC updates required
  - Placeholder only until Phase 3
  - Hexagram draw + interpretation outline documented
  - Not in MVP critical path
- **New stories in Notion not in backlog:** **NS-168**, **NS-169**, **NS-170**, **NS-171** appended
- **Files list for NS-52:** filled (was empty) with Explore stub UI + Phase 3 outline doc + Linux/XCTest contracts
- **Current story:** NS-52 (depends_on [] ✅)
- **Notion status:** NS-52 → In progress


## 2026-09-28T16:10Z — Daily sync (NS-49 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-49](https://app.notion.com/p/3ab7161f1261816a8131edbd989ce903) + Product Spec §5.3 step 12 宮干四化
- **Notion last edited (spec page):** 2026-08-10T07:49:09.840Z (unchanged vs last run)
- **NS-49 AC vs backlog:** identical — no AC updates required
  - Compute palace-stem 四化 for all 12 palaces
  - Distinguish self-transformation vs inward from opposite palace
  - Overlay toggle in chart UI
  - Premium-gated
- **New stories in Notion not in backlog:** **NS-164**, **NS-165**, **NS-166**, **NS-167** appended
- **Files list for NS-49:** filled (was empty) with palace_sihua engine + chart serialize + 宮干 toggle UI + premium `gonggan_sihua` + tests
- **Current story:** NS-49 (depends_on [] ✅)
- **Notion status:** NS-49 → In progress

## 2026-09-27T16:05Z — Daily sync (NS-48 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-48](https://app.notion.com/p/3ab7161f126181a4abb3c24b4a6a59dc) + Product Spec §5.5 四化派別
- **Notion last edited (spec page):** 2026-08-10T07:49:09.840Z (unchanged vs last run)
- **NS-48 AC vs backlog:** identical — no AC updates required
  - Setting in Profile
  - Regenerates chart with selected table
  - Custom mapping UI for advanced users
  - Default remains 中州派
- **New stories in Notion not in backlog:** none (queried Stories DB ≥ NS-160; empty beyond NS-163)
- **Files list for NS-48:** filled (was empty) with engine 三合/custom tables + profile settings API + Profile/自訂 UI + tests
- **Current story:** NS-48 (depends_on [] ✅)
- **Notion status:** NS-48 → In progress

## 2026-09-26T16:05Z — Daily sync (NS-47 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-47](https://app.notion.com/p/3ab7161f1261812a90c1eed0955e9565) + Product Spec §3.3 Tab 4 命理學堂
- **Notion last edited (spec page):** 2026-08-10T07:49:09.840Z (unchanged vs last run)
- **NS-47 AC vs backlog:** identical — no AC updates required
  - Glossaries: 干支/十神/五行/神煞 + 十四主星/十二宮/四化/輔煞
  - 八字 vs 紫微 comparison guide
  - Linked from chart tap explanations
  - Content editable without app release (CMS or MD in backend)
- **New stories in Notion not in backlog:** **NS-160**, **NS-161**, **NS-162**, **NS-163** appended
- **Files list for NS-47:** filled (was empty) with glossary MD CMS + API + Explore academy UI + chart-tap links + tests
- **Current story:** NS-47 (depends_on [] ✅)
- **Notion status:** NS-47 → In progress
## 2026-09-25T16:10Z — Daily sync (NS-46 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-46](https://app.notion.com/p/3ab7161f126181efa835efe5a2f17d1b) + Product Spec §3.3 Tab 2 shareable daily card / Phase 2
- **Notion last edited (spec page):** 2026-08-10T07:49:09.840Z (unchanged vs last run)
- **NS-46 AC vs backlog:** identical — no AC updates required
  - Generate dark share card image (S3)
  - Native share sheet
  - Stories-friendly aspect ratio
  - No PII beyond chosen display name
- **New stories in Notion not in backlog:** **NS-156**, **NS-157**, **NS-158**, **NS-159** appended
- **Files list for NS-46:** filled (was empty) with share_card/storage API + Daily share UI + tests
- **Current story:** NS-46 (depends_on [] ✅)
- **Notion status:** NS-46 → In progress

## 2026-09-24T16:05Z — Daily sync (NS-45 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-45](https://app.notion.com/p/3ab7161f126181d4baf4fa5fb914acb6) + Product Spec §2.3 八字×紫微 Cross-Analysis
- **Notion last edited (spec page):** 2026-08-10T07:49:09.840Z (unchanged vs last run)
- **NS-45 AC vs backlog:** identical — no AC updates required
  - 雙盤對照 UI with shared theme highlights
  - AI unified themes: 財運/事業/感情/健康
  - When systems diverge, show both perspectives
  - Premium-gated
- **New stories in Notion not in backlog:** none (queried Stories DB NS-15x/NS-16x; empty)
- **Files list for NS-45:** filled (was empty) with cross-analysis service/API + 命盤 UI + tests
- **Current story:** NS-45 (depends_on [] ✅)

## 2026-09-23T16:05Z — Daily sync (NS-44 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-44](https://app.notion.com/p/3ab7161f1261814c9b63cda56c0f3863) + Product Spec §3.3 Explore / §6 Premium AI Q&A
- **Notion last edited (spec page):** 2026-08-10T07:49:09.840Z (unchanged vs last run)
- **NS-44 AC vs backlog:** identical — no AC updates required
  - Chat UI in Explore tab
  - Answers cite 八字 and/or 紫微 chart facts
  - Rate limits: free limited / premium unlimited
  - Safety + RAG grounding
- **New stories in Notion not in backlog:** none (queried Stories DB; no NS-156+)
- **Files list for NS-44:** filled (was empty) with QA service/API + Explore chat UI + tests
- **Current story:** NS-44 (depends_on [] ✅)

## 2026-09-22T16:10Z — Daily sync (NS-43 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-43](https://app.notion.com/p/3ab7161f126181ac845ae91355268b74) + Product Spec §6
- **Notion last edited (spec page):** 2026-08-10T07:49:09.840Z (unchanged vs last run)
- **NS-43 AC vs backlog:** identical — no AC updates required
  - StoreKit 2 monthly + yearly SKUs at locked prices ($7.99/mo · $59.99/yr)
  - Server-side receipt / Transaction validation; update `premium_until`
  - Restore purchases
  - Localized pricing for TW/HK/SG storefronts
  - Paywall UI matches 水墨 design system
- **New stories in Notion not in backlog:** **NS-154**, **NS-155** appended
- **Files list for NS-43:** filled (was empty) with StoreKit manager + verify API + paywall + tests
- **Current story:** NS-43 (depends_on [] ✅)

## 2026-09-21T16:10Z — Daily sync (NS-51 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-51](https://app.notion.com/p/3ab7161f1261812d9c82d763dfb8924f) + Tech Spec §9 + Privacy × API brief
- **Notion last edited (spec page):** 2026-08-10T07:49:09.840Z (unchanged vs last run)
- **NS-51 AC vs backlog:** **updated** — Notion had 2 extra ACs not in local backlog; synced:
  - Listing copy avoids 算命/占卜; personality/insights framing
  - Privacy policy + birth data use documented
  - Policy: birth data only for 八字/紫微; never sold; not shared with advertisers
  - App Privacy Nutrition Labels: Birth Date = App Functionality; Tracking = No
  - Screenshots match dark premium UI
  - TestFlight / internal beta checklist
- **New stories in Notion not in backlog:** **NS-146 … NS-153** appended
- **Files list for NS-51:** filled (was empty) with `docs/store/*`, PrivacyInfo.xcprivacy, Brand/Profile wiring, tests
- **Current story:** NS-51 (depends_on [] ✅)

## 2026-09-20T16:05Z — Daily sync (NS-50 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-50](https://app.notion.com/p/3ab7161f1261817098a8c8778d8941ce) + Tech Spec §4.5
- **Notion last edited (spec page):** 2026-08-10T07:49:09.840Z (unchanged vs last run)
- **NS-50 AC vs backlog:** identical — no AC updates required
  - Events: signup, birth_submit, chart_view_bazi, chart_view_ziwei, daily_open, push_opt_in, friend_add, paywall_view
  - Mixpanel or Amplitude wired
  - Dashboard for D7, DAU/MAU, dual-toggle usage
- **New stories in Notion not in backlog:** none detected this run
- **Files list for NS-50:** filled (was empty) with Analytics module + call-site wiring + dashboard JSON + tests
- **Current story:** NS-50 (depends_on [] ✅)

## 2026-09-19T16:20Z — Daily sync (NS-31 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-31](https://app.notion.com/p/3ab7161f1261817da4f5c8f0017d68fe) + Stories DB
- **Notion last edited (spec page):** 2026-08-10T07:49:09.840Z (unchanged vs last run)
- **NS-31 AC vs backlog:** identical — no AC updates required
  - Horizontal scroll; current period highlighted
  - Tap period → chart updates to that 大限
  - AI interpretation hook for premium (Phase 2 OK to stub)
- **New stories in Notion not in backlog:** none detected this run (query NS-14x/15x empty beyond existing NS-144/145)
- **Files list for NS-31:** filled (was empty) with DaxianEngine + grid timeline wire + tests
- **Current story:** NS-31 (depends_on [] ✅)

## 2026-09-18T16:10Z — Daily sync (NS-30 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-30](https://app.notion.com/p/3ab7161f126181419eabfd2ff7774d7d) + Stories DB
- **Notion last edited (spec page):** 2026-08-10T07:49:09.840Z (unchanged vs last run)
- **NS-30 AC vs backlog:** identical — no AC updates required
  - Toggles: 本命(紅) / 大限(綠) / 流年(藍) / 流月(橘)
  - Can combine overlays
  - Free tier may limit to 本命 only (align with monetization)
  - 「三易合一」palace names when viewing 流年
- **New stories in Notion not in backlog:** none detected this run
- **Files list for NS-30:** filled (was empty) with SiHua overlay engine/view + ChartHome wire + tests
- **Current story:** NS-30 (depends_on [] ✅)

## 2026-09-16T16:10Z — Daily sync (NS-24 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-24](https://app.notion.com/p/3ab7161f126181dc9267c0b4d1afc7ea) + Stories DB
- **Notion last edited (spec page):** 2026-08-10T07:49:09.840Z (unchanged vs last run)
- **NS-24 AC vs backlog:** identical — no AC updates required
  - 八字四柱 card-flip animation
  - 紫微十二宮 build animation
  - Summary card: 五行 + 命宮主星
  - Loading/error states; reduced-motion support
- **New stories in Notion not in backlog:** **NS-144**, **NS-145** appended
- **Files list for NS-24:** filled (was empty) with DualChartReveal model/view + onboarding wire + tests
- **Current story:** NS-24 (depends_on [] ✅)
- **Notion status:** NS-24 → Done (ACs checked + completion notes); merged PR #49

## 2026-09-15T16:05Z — Daily sync (NS-19 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-19](https://app.notion.com/p/3ab7161f126181c2a4bdd6fd5d011885) + local `stories/backlog.json`
- **Notion MCP:** namespace reported `ready` but **no tools exposed** this run (`GetDynamicTools` → empty; `CallDynamicTool` → server missing). Spec page HTML fetch returned shell only (no AC text). **Unable to live-diff Notion** — used local backlog AC (last synced 2026-09-14; `notion_spec_last_edited` still `2026-08-10T07:49:09.840Z`).
- **NS-19 AC vs backlog:** unchanged
  - 大限 start + direction from gender + 五行局
  - Palace rotation for 大限 / 流年 / 流月 / 流日
  - Transit 四化 for selected period
  - Current periods flagged for daily reading
  - MVP: 本命+大限+流年 required; 流時 = Phase 2
- **New stories in Notion not in backlog:** not checked (MCP unavailable) — no append
- **Files list for NS-19:** filled (was empty) with `transits.py` + reference JSON + tests + `__init__` exports
- **Current story:** NS-19 (depends_on [] ✅)
- **Notion status:** NS-19 → Done (ACs checked + completion notes); MCP recovered mid-run

## 2026-09-14T16:05Z — Daily sync (NS-11 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-11](https://app.notion.com/p/3ab7161f126181f08ca8f123bb47c055) + Stories DB
- **Notion last edited (spec page):** 2026-08-10T07:49:09.840Z (unchanged vs last run)
- **NS-11 AC vs backlog:** identical — no AC updates required
  - 大運起運 from gender + year stem yin/yang
  - Sequence of 10-year 大運 pillars
  - 流年 for selected decade; 流月 for selected year
  - Current period flagged
  - Golden tests vs reference engine
- **New stories in Notion not in backlog:** **NS-142, NS-143** appended
- **Files list for NS-11:** filled (was empty) with `dayun.py` + reference JSON + tests
- **Current story:** NS-11 (depends_on [] ✅)
- **Notion status:** NS-11 → In progress

## 2026-09-13T16:05Z — Daily sync (NS-42 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-42](https://app.notion.com/p/3ab7161f126181e39e94d8ae8a60ecb8) + Stories DB
- **Notion last edited (spec page):** 2026-08-10T07:49:09.840Z (unchanged vs last run)
- **NS-42 AC vs backlog:** aligned to Notion — Free dual 本命盤 + daily + 1 friend + summaries; Premium gates timelines / unlimited friends / deep AI / 四化 overlays / cross-analysis; soft paywall **$7.99/mo**; entitlement → `premium_until`; dual 本命盤 stays free
- **New stories in Notion not in backlog:** **NS-140, NS-141** appended
- **Files list for NS-42:** filled (was empty) with entitlements API + soft paywall + tests
- **Current story:** NS-42 (depends_on [] ✅)
- **Notion status:** NS-42 → In progress

## 2026-09-12T16:05Z — Daily sync (NS-36 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-36](https://app.notion.com/p/3ab7161f1261813b8240cd6908e74ffd) + Stories DB
- **Notion last edited (spec page):** 2026-08-10T07:49:09.840Z (unchanged vs last run)
- **NS-36 AC vs backlog:** identical — no AC updates required
  - 八字: 五行互補, 天干合, 地支合/沖/刑/害
  - 紫微: 命宮主星配對, 夫妻宮交叉, 四化互飛 (basic)
  - Overall score + category breakdowns
  - Engine logic unit-tested
- **New stories in Notion not in backlog:** **NS-136, NS-137, NS-138, NS-139** appended
- **Files list for NS-36:** filled (was empty) with compatibility engine + service bridge + tests
- **Current story:** NS-36 (depends_on [] ✅)
- **Notion status:** NS-36 → In progress

## 2026-09-11T16:05Z — Daily sync (NS-35 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-35](https://app.notion.com/p/3ab7161f1261818abd7fc770c04caeea) + Stories DB
- **Notion last edited (spec page):** 2026-08-10T07:49:09.840Z (unchanged vs last run)
- **NS-35 AC vs backlog:** identical — no AC updates required
  - Add friend via username or QR (contacts optional)
  - Free: 1 friend comparison
  - Dual score: 八字 + 紫微
  - Categories: 愛情/友情/事業夥伴
  - Permission model for sharing chart data
- **New stories in Notion not in backlog:** **NS-134**, **NS-135** appended (白話先 jargon disclosure; 溫故 soft resurfacing)
- **Files list for NS-35:** filled (was empty) with friendships API + dual score + MatchHomeView + tests
- **Current story:** NS-35 (depends_on [] ✅)
- **Notion status:** NS-35 → In progress

## 2026-09-10T16:05Z — Daily sync (NS-41 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-41](https://app.notion.com/p/3ab7161f126181e5bdf8dbba0d1b1b7a) + Stories DB
- **Notion last edited (spec page):** 2026-08-10T07:49:09.840Z (unchanged vs last run)
- **NS-41 AC vs backlog:** identical — no AC updates required
  - Tokens: 墨黑 `#1A1A1A`, 硃紅 `#C41E3A`, Gold `#D4AF37`, Parchment `#F5F0E8`
  - Fonts: 思源宋體 / Noto Serif CJK · 蘋方 / PingFang · decorative 篆書
  - Dark mode default (宣紙 on ink stone); light mode variant
  - SwiftUI design tokens / Asset Catalog + shared Style modifiers
  - Motion: ink dissolve, 太極 spinner, pillar flip, star shimmer
  - Iconography: line-art 水墨; unique glyphs for 十四主星
- **New stories in Notion not in backlog:** **NS-132**, **NS-133** appended (合盤 invitee land; 「何以如此」 dual provenance)
- **Files list for NS-41:** filled (was empty) with Design + Assets + tests
- **Current story:** NS-41 (depends_on [] ✅)
- **Notion status:** NS-41 → In progress

## 2026-09-09T16:05Z — Daily sync (NS-40 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-40](https://app.notion.com/p/3ab7161f126181b4a341db5582bdaa5c) + Stories DB
- **Notion last edited (spec page):** 2026-08-10T07:49:09.840Z (unchanged vs last run)
- **NS-40 AC vs backlog:** identical — no AC updates required
  - Jinja2 prompt templates inject dual-chart transit context
  - System prompt enforces tone + safety rules
  - Moderation rejects harmful outputs
  - Sample library of approved push/daily lines for QA
  - zh-TW primary; en secondary generation path stubbed
- **New stories in Notion not in backlog:** **NS-130**, **NS-131** appended (focus lens; Stories 「只帶一句」 composition)
- **Files list for NS-40:** filled (was empty) with AI daily-insight modules + tests
- **Current story:** NS-40 (depends_on [] ✅)
- **Notion status:** NS-40 → In progress

## 2026-09-08T16:02Z — Daily sync (NS-39 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-39](https://app.notion.com/p/3ab7161f1261816283b3c5bd624a9f9c) + Tech Spec §4.4 RAG + Stories DB
- **Product Spec last edited (fetch stamp):** 2026-08-10T07:49:09.840Z — no requirement drift vs backlog
- **NS-39 AC vs backlog:** identical
  - Curated corpus chunked by (star, palace, aspect) / 十神 themes
  - Embeddings in pgvector or Pinecone
  - Retrieval used in daily + card prompts
  - Domain expert review workflow for new chunks
- **New stories in Notion not in backlog:** **NS-128**, **NS-129** appended (push TZ day-key; provisional quiet trial)
- **Current story:** NS-39 (depends_on [] ✅)
- **Notion status:** NS-39 → In progress
- **Files inferred (backlog `files` was empty):**
  - `backend/app/ai/rag/**` (corpus, embeddings, store, retrieve, review)
  - `backend/app/ai/rag/data/curated_corpus.json`
  - `backend/app/ai/prompts.py` + Jinja templates (star/palace/daily)
  - `backend/app/ai/service.py`
  - `backend/app/models/knowledge_chunk.py`
  - `backend/app/schemas/rag.py`, `backend/app/api/rag.py`
  - `backend/app/services/daily_batch.py`
  - `backend/alembic/versions/20260908_ns39_knowledge_chunks.py`
  - `backend/tests/test_rag_ns39.py`


## 2026-09-07T16:04Z — Daily sync (NS-38 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-38](https://app.notion.com/p/3ab7161f126181538219c93a9007cfa2) + Tech Spec F4 / §4.4 + Stories DB
- **Product Spec last edited (fetch stamp):** 2026-08-10T07:49:09.840Z — no requirement drift vs backlog (`notion_spec_last_edited` unchanged)
- **NS-38 AC vs backlog:** identical
  - Tap star/palace → bottom sheet with AI text
  - Prompt injects star + palace + brightness + 四化 context
  - Tone: modern, philosophical; bilingual-ready
  - Safety filter: no death/illness/fear predictions
  - Cache repeated explanations
- **Stories DB:** no new Story IDs beyond backlog; NS-38 Status → In progress
- **Current story:** NS-38 (depends_on [] ✅)

## 2026-09-06T16:20Z — Daily sync (NS-37 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-37](https://app.notion.com/p/3ab7161f12618135840bd73c68a287b2) + Tech Spec F9 + Stories DB
- **Product Spec last edited (fetch stamp):** 2026-08-10T07:49:09.840Z — no requirement drift vs backlog
- **NS-37 AC vs backlog:** identical
  - Edit birth data → regenerates charts
  - 定盤輔助 entry point
  - Notification preferences
  - Language: zh-TW primary; en secondary stub OK
  - Dark/light mode (default dark)
  - Saved charts for multiple people (at least self + 1)
- **New stories in Notion not in backlog:** NS-118, NS-119, NS-120, NS-121, NS-122, NS-123, NS-124, NS-125, NS-126, NS-127 appended (NS-118…NS-127)
- **Current story:** NS-37 (depends_on [] ✅)
- **Notion status:** NS-37 → In progress

## 2026-09-05T16:05Z — Daily sync (NS-34 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-34](https://app.notion.com/p/3ab7161f126181cba034fa613aae93ca) + Tech Spec F8 + Stories DB
- **Product Spec last edited (fetch stamp):** 2026-08-10T07:49:09.840Z — no requirement drift vs backlog
- **NS-34 AC vs backlog:** identical
  - APNs integrated in SwiftUI app
  - Default send ~8:00am local
  - Copy merges 八字 + 紫微; Co-Star-style tone; no fear-based language
  - Opt-in requested during onboarding
  - Preference toggle in Profile
  - Backend dispatch job after daily reading batch
- **New stories in Notion not in backlog:** none (max still NS-117)
- **Current story:** NS-34 (depends_on [] ✅)
- **Notion status:** NS-34 → In progress
- **Files inferred (backlog `files` was empty):**
  - `backend/app/models/push_device.py`
  - `backend/app/schemas/push.py`
  - `backend/app/api/push.py`
  - `backend/app/services/push_copy.py`
  - `backend/app/services/push_dispatch.py`
  - `backend/app/services/apns.py`
  - `backend/app/tasks/push_notifications.py`
  - `backend/alembic/versions/20260905_ns34_push_devices.py`
  - `backend/tests/test_push_ns34.py`
  - `ios/NorthStar/Services/PushNotificationService.swift`
  - `ios/NorthStar/Services/DailyReminderScheduler.swift`
  - `ios/NorthStar/Services/DailyGuidanceLibrary.swift`
  - `ios/NorthStar/Engine/BaZi/BaZiDailyEngine.swift`
  - `ios/NorthStar/NorthStar.entitlements`
  - `ios/NorthStar/NorthStarApp.swift`
  - `ios/NorthStarTests/PushNotificationTests.swift`

## 2026-09-04T16:05Z — Daily sync (NS-33 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-33](https://app.notion.com/p/3ab7161f126181eba0e3fc0722ea3bc0) + Tech Spec §4.4 + Stories DB
- **Product Spec last edited (fetch stamp):** 2026-08-10T07:49:09.840Z — no requirement drift vs backlog `notion_spec_last_edited`
- **NS-33 AC vs backlog:** identical
  - Scheduled ~4:00am per user timezone
  - Generates transit_data + reading_text
  - Cached in Redis; persisted in daily_readings
  - Idempotent for same user+date
  - Failure alerting + retry
- **New stories in Notion not in backlog:** none (max still NS-117)
- **Current story:** NS-33 (depends_on [] ✅) → **completed**
- **Next story:** NS-34 (Push — daily personalized notification)
- **Notion status:** NS-33 → Done; all AC checkboxes marked complete
- **Delivered:** Celery Beat/worker, daily_batch service, Redis daily reading cache, docker-compose celery services, 28 tests (170 app + 560 engine green)
- **Files inferred (backlog `files` was empty):**
  - `backend/app/celery_app.py`
  - `backend/app/tasks/daily_readings.py`
  - `backend/app/services/daily_batch.py`
  - `backend/app/services/daily_batch_sql.py`
  - `backend/app/daily_reading_cache.py`
  - `backend/app/observability.py`
  - `backend/requirements.txt`
  - `infra/docker-compose.yml`
  - `backend/tests/test_daily_batch_ns33.py`

## 2026-09-03T16:05Z — Daily sync (NS-32 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-32](https://app.notion.com/p/3ab7161f126181fa91d7c36c31cff005) + Stories DB
- **Product Spec last edited (fetch stamp):** 2026-07-28T09:06:01Z — no requirement drift for NS-32
- **NS-32 AC vs backlog:** identical
- **New stories in Notion not in backlog:** none
- **Current story:** NS-32 (depends_on [] ✅) → **completed**
- **Next story:** NS-33 (Daily reading batch job — Celery)
- **Notion status:** NS-32 → Done; all AC checkboxes marked complete
- **Delivered:** backend/engine/daily/transit.py, POST /daily/fortune, DailyHomeView 紫微流日 section, 30 tests (702 total green)

## 2026-09-02T16:05Z — Daily sync (NS-29 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-29](https://app.notion.com/p/3ab7161f126181fb9fa7fc763db524e5) + Stories DB
- **Product Spec last edited (fetch stamp):** 2026-08-10T07:49:09Z — no requirement drift for NS-29 紫微 View
- **NS-29 AC vs backlog:** identical
  - Traditional 4×3 square grid + center info panel
  - 14 majors + MVP 輔/煞 stars rendered
  - Brightness badges (廟/旺/…/陷)
  - Tap star → detail sheet; tap palace → palace analysis
  - Responsive on iPhone sizes; 水墨 glow for 廟/旺, muted for 陷
- **New stories in Notion not in backlog:** **NS-116**, **NS-117** appended (free ritual paywall policy + 「兩種天氣」 soft-divergence)
- **Current story:** NS-29 (depends_on [] ✅)
- **Notion status:** NS-29 → In progress
- **Files inferred (backlog `files` was empty):**
  - `ios/NorthStar/Engine/ZiWei/StarBrightness.swift`
  - `ios/NorthStar/Engine/ZiWei/ZiWeiGridLayout.swift`
  - `ios/NorthStar/Views/ZiWeiPalaceGridView.swift`
  - `ios/NorthStar/Models/DualChart.swift`
  - `ios/NorthStar/Views/ChartHomeView.swift`
  - `backend/engine/ziwei/chart.py`
  - `ios/NorthStarTests/ZiWeiPalaceGridTests.swift`
  - `backend/tests/test_ziwei_palace_grid_ns29.py`

## 2026-09-01T16:05Z — Daily sync (NS-28 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-28](https://app.notion.com/p/3ab7161f12618105941bce0090489325) + Stories DB
- **Product Spec last edited (fetch stamp):** 2026-08-10T07:49:09Z — no requirement drift for NS-28 八字 View
- **NS-28 AC vs backlog:** identical
  - 四柱 display with color-coded 五行
  - 十神 overlay toggle
  - Horizontal 大運 timeline (tappable decades)
  - 流年/流月 drill-down
  - 神煞 tap → explanation (reframe glossary per 神煞恐懼清單 policy)
  - 五行 radar + 格局/喜用神 summary
- **New stories in Notion not in backlog:** **NS-114**, **NS-115** appended (push cooldown + category prefs)
- **Current story:** NS-28 (depends_on [] ✅)
- **Notion status:** NS-28 → In progress
- **Files inferred (backlog `files` was empty):**
  - `ios/NorthStar/Design/WuXingColors.swift`
  - `ios/NorthStar/Engine/BaZi/DayunEngine.swift`
  - `ios/NorthStar/Views/WuXingRadarView.swift`
  - `ios/NorthStar/Views/BaZiInteractiveChartView.swift`
  - `ios/NorthStar/Views/ChartHomeView.swift`
  - `ios/NorthStarTests/BaZiInteractiveChartTests.swift`
  - `backend/tests/test_bazi_interactive_ns28.py`

## 2026-08-31T16:05Z — Daily sync (NS-27 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-27](https://app.notion.com/p/3ab7161f126181b4a051ddfe78a4abc6) + Stories DB
- **Product Spec last edited (fetch stamp):** 2026-08-30T16:08:03Z — no requirement drift for NS-27
- **NS-27 AC vs backlog:** identical
  - Segmented control: [八字] | [紫微]
  - State persists within session
  - Smooth transition between views
- **New stories in Notion not in backlog:** **NS-112**, **NS-113** appended (morning micro-intent + Daily day-bound freshness)
- **Current story:** NS-27 (depends_on [] ✅)
- **Notion status:** NS-27 → In progress

## 2026-08-30T16:05Z — NS-26 run

- **Source:** [NS-26](https://app.notion.com/p/3ab7161f126181de980eddfdbb6b8c12) + Product Spec §3.3 Tab 1 雙盤 Summary Card
- **Product Spec last edited (fetch stamp):** 2026-08-29T16:06:32Z — no story-list drift vs local backlog (NS-01…NS-111)
- **NS-26 AC vs backlog:** identical — no requirement drift
  - Shows e.g. 「壬水 · 紫微天府」
  - Always visible at top of 命盤 tab
  - Updates when birth data changes
- **New stories in Notion not in backlog:** none (max Name still NS-111)
- **Gap vs prior ChartHomeView:** identity only rendered when `environment.chart` synced; offline path used `"旅人 · 乙木日主"` not dual 日主·命宮主星; no dedicated always-on card; birth/定盤 change did not clear stale chart identity before re-sync
- **Files inferred (backlog `files` was empty):**
  - `ios/NorthStar/Models/DualIdentitySummary.swift`
  - `ios/NorthStar/Views/DualIdentityCard.swift`
  - `ios/NorthStar/Views/ChartHomeView.swift`
  - `ios/NorthStar/App/AppEnvironment.swift`
  - `ios/NorthStar/Views/ProfileView.swift`
  - `ios/NorthStar/Engine/BaZi/NatalBaZi.swift`
  - `ios/NorthStarTests/DualIdentityCardTests.swift`
- **Notion status:** NS-26 → In progress

## 2026-08-29T16:20Z — NS-25 run

- **Source:** [NS-25](https://app.notion.com/p/3ab7161f12618112a0fbca0a2c23a230) + Product Spec §3.2 / §4.1
- **Product Spec last edited (fetch stamp):** 2026-08-29T16:06:32Z — story-list drift detected
- **NS-25 AC vs backlog:** identical — no requirement drift
  - Tabs: 命盤 / 每日 / 合盤 / 探索 / 我的
  - Explore tab can be placeholder shell in MVP
  - Deep link / state restored on relaunch
  - Tab bar styled per 水墨 design system
  - Dual 八字 + 紫微 available from 命盤 at launch
- **New stories in Notion not in backlog:** appended **NS-106…NS-111** (engagement/retention follow-ups). Local was 104 stories; Notion Stories DB count 112 rows (auto-id ≠ Name id). NS-82 still absent from Notion Name query — left uncreated.
- **Gap vs prior MainTabView:** tab order was 每日-first (Co-Star habit); Spec §3.2 / NS-25 require 命盤-first; no AppStorage restore; no URL scheme / deep-link router; Explore already placeholder
- **Files inferred (backlog `files` was empty):**
  - `ios/NorthStar/Navigation/AppTab.swift`
  - `ios/NorthStar/Navigation/AppNavigationStore.swift`
  - `ios/NorthStar/Navigation/InkTabBarAppearance.swift`
  - `ios/NorthStar/Views/MainTabView.swift`
  - `ios/NorthStar/NorthStarApp.swift`, `ios/NorthStar/Views/RootView.swift`
  - `ios/NorthStar/Info.plist`
  - `ios/NorthStarTests/AppTabShellTests.swift`
- **Notion status:** NS-25 → In progress

## 2026-08-28T16:15Z — NS-20 run

- **Source:** [NS-20](https://app.notion.com/p/3ab7161f1261810983ebc20186710661) + Product Spec §2.3 雙盤 / Tech Spec `chart_serializer`
- **Product Spec last edited (fetch stamp):** 2026-08-27T16:04:39Z — no story-list drift vs local backlog
- **NS-20 AC vs backlog:** identical — no requirement drift
  - POST /charts/generate returns both 八字 + 紫微 JSON
  - Redis cache by normalized birth inputs + school settings
  - Identity summary: 日主 + 命宮主星 combo
  - OpenAPI schema published
  - Latency target documented for cached vs cold
  - Integration tests assert both chart payloads present
- **New stories in Notion not in backlog:** none detected for this run
- **Gap vs prior partial NS-20:** generate + identity already existed; adding Redis cache, X-Cache headers, latency doc, OpenAPI identity schema, AC tests
- **Files inferred (backlog `files` was empty):**
  - `backend/app/chart_cache.py`
  - `backend/app/api/charts.py`, `backend/app/schemas/charts.py`
  - `backend/tests/test_charts_api.py`
  - `backend/requirements.txt`
  - `docs/api/charts_latency.md`
- **Notion status:** NS-20 → In progress

## 2026-08-27T16:10Z — NS-23 run

- **Source:** [NS-23](https://app.notion.com/p/3ab7161f126181fba7faeb539250aeb4) + Product Spec §3.1 / §10
- **NS-23 AC vs backlog:** identical — no requirement drift
  - Show current + adjacent 時辰 variants
  - Highlight what changes (命宮 / key stars)
  - User can confirm selected chart
  - Re-accessible from Profile
- **New stories in Notion not in backlog:** none detected for this run
- **Files inferred (backlog `files` was empty):**
  - `backend/engine/ziwei/dingpan.py`, `backend/engine/tests/test_dingpan_ns23.py`
  - `backend/app/api/charts.py`, `backend/app/schemas/charts.py`, `backend/tests/test_charts_api.py`
  - `ios/NorthStar/Onboarding/DingpanAssist.swift`, `ios/NorthStar/Views/DingpanAssistView.swift`
  - `ios/NorthStar/Views/OnboardingView.swift`, `ios/NorthStar/Views/ProfileView.swift`
  - `ios/NorthStar/Networking/APIClient.swift`, `ios/NorthStarTests/DingpanAssistTests.swift`
- **Notion status:** NS-23 → In progress



- **Source:** [NS-22](https://app.notion.com/p/3ab7161f126181c99200ea3956f143ef) + Product Spec §3.1
- **NS-22 AC vs backlog:** identical — no requirement drift
- **Gap close vs prior OnboardingView:** added Welcome step; 西曆/農曆 toggle; 十二時辰 grid + exact time optional; city search; gender required; dark + one-focus steps
- **Version bump for TestFlight:** 0.5.1 (6)
- **Notion status:** NS-22 → In progress


## 2026-08-27T02:55Z — Daily sync (NS-04 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-04](https://app.notion.com/p/3ab7161f1261817e91bdea66ca3eb90a) + Stories DB `collection://3ab7161f-1261-8003-ab0f-000bb8f0ac2c`
- **Notion last edited (spec page):** view stamp 2026-08-26T16:03:58Z (fetched 2026-08-27)
- **NS-04 AC vs backlog:** identical — no requirement drift
  - Sign in with Apple works on iOS
  - Backend issues JWT; protected routes reject unauthenticated calls
  - User row created/upserted on first login
  - Logout clears local session
  - (Stretch) Firebase Auth wrapper ready for Google/WeChat later
- **New stories in Notion not in backlog:** appended **NS-88–NS-105** (18 stories)
  - Engagement / Daily weather ethics, 合盤 consent & lens, onboarding handoff, push payload contracts
  - Local IDs follow Name prefix (`NS-88`…); Notion auto Story ID property still drifts
  - Skipped orphan row 「Implement Agent skills」 (no NS-id)
- **Current story:** NS-04 (depends_on [] — schema `users.apple_sub` from NS-03)
- **Notion status:** NS-04 → In progress
- **Files inferred (backlog `files` was empty):** backend `app/auth/**`, `app/api/auth.py`, `app/db.py`, `tests/test_auth_ns04.py`; iOS `Auth/**`, `SignInView`, entitlements, session tests


## 2026-08-12T16:10Z — Daily sync (NS-21 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-21](https://app.notion.com/p/3ab7161f126181ef8370dfde6af7f0ca) + Stories DB `collection://3ab7161f-1261-8003-ab0f-000bb8f0ac2c`
- **Notion last edited (spec page):** unchanged (view stamp 2026-08-10T16:07:27Z; fetched 2026-08-12)
- **NS-21 AC vs backlog:** identical — no updates required
  - ≥24 full-chart 紫微 snapshots (every star/palace)
  - ≥20 八字 reference cases
  - CI fails on mismatch with clear diff report
  - Process for adding golden cases with domain expert
- **New stories in Notion not in backlog:** appended **NS-79, NS-80, NS-81, NS-83–NS-87**
  - NS-79 Fly.io chart API (In progress on Notion)
  - NS-80/81 brand + technical ID migration (Done on Notion)
  - NS-83–85 natal life brief pack/engine/UI (Done on Notion)
  - NS-86/87 push soft-ask + ritual clock (Not started)
  - Note: Notion auto Story ID property drifts vs Name prefix; local IDs follow Name (`NS-79`…)
  - No NS-82 row found in Stories DB
- **Current story:** NS-21 (depends_on [] — validation suite over NS-09/13–18 fixtures)
- **Notion status:** NS-21 → In progress
- **Files inferred (backlog `files` was empty):** `backend/engine/validation/**`, `backend/engine/data/ziwei_full_chart_snapshots.json`, `backend/engine/tests/test_engine_validation.py`, `docs/engine/golden-cases.md`, `.github/workflows/ci.yml`

## 2026-08-10T09:45Z — Engagement automation PR merge prep

- Kept daily + weekly engagement research-writer prompts under `.cursor/automations/`
- Brand note: user-facing product name is **NorthStar**; 北辰 may appear as cultural secondary wording in research prompts

## 2026-08-07T07:50Z — Daily engagement automation prompt

- **Prompt file:** `.cursor/automations/daily-engagement-research-writer.prompt.md`
- **Notion setup updated:** daily schedule + full paste prompt on [Setup page](https://app.notion.com/p/3b57161f12618136b56ae86f21b975fc)
- **Cadence:** daily theme rotation; 0–3 stories/day + research brief note

## 2026-08-07T07:45Z — Engagement research writer prep

- **Added Notion:** [Cursor Automations — Setup (NorthStar Engagement Writer)](https://app.notion.com/p/3b57161f12618136b56ae86f21b975fc) + [Research Brief — Positive Engagement](https://app.notion.com/p/3b57161f1261810c8d1dd19db0bdb0a2)
- **Seeded stories:** NS-60…NS-67 (engagement / positive life-guidance habit) on Development Stories
- **Repo mirror:** `.cursor/automations/engagement-research-writer.prompt.md`, `docs/agent-loop/engagement-research-writer.md`
- **Note:** Create the live Cursor Automation manually at cursor.com/automations (API cannot create it from cloud agents).

## 2026-08-09T16:05Z — Daily sync (NS-18 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-18](https://app.notion.com/p/3ab7161f12618101bb93cdd57d0c9cd1) + [Story board](https://app.notion.com/p/3ab7161f126180bdbbaaea9e398f99e9)
- **Notion last edited (spec page):** unchanged (view stamp 2026-08-09T16:02:15Z; fetched 2026-08-09)
- **NS-18 AC vs backlog:** identical — no updates required
  - Brightness for 14 majors × 12 palaces
  - Levels: 廟/旺/得/利/平/不/陷
  - Included in chart serialization
  - Table data versioned + tested
- **New stories in Notion not in backlog:** appended **NS-70–NS-78**
  - NS-70/71 retention (Pause + long-gap re-entry) — created 2026-08-08
  - NS-72–76 offline-first BaZi daily loop — Notion Status=Done on iOS track; kept in local backlog as `not_started` for this engine automation (do not jump ahead)
  - NS-77/78 morning cold-open + 「今日已讀」 — created 2026-08-09
- **Current story:** NS-18 (depends_on [] — uses major-star branch indices from NS-15)
- **Notion status:** NS-18 → In progress
- **Files inferred (backlog `files` was empty):** `backend/engine/ziwei/brightness.py`, `backend/engine/ziwei/__init__.py`, `backend/engine/data/ziwei_brightness_reference.json`, `backend/engine/tests/test_ziwei_brightness.py`
- **Note:** Canonical table = classical 十四主星亮度 (寅起序 from common 安星訣 / iztro reference), stored as 子=0…亥=11 to match engine branch indices. Levels include 不 (=不得地).

## 2026-08-08T16:05Z — Daily sync (NS-17 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-17](https://app.notion.com/p/3ab7161f126181fdb112fc8f1b2e437c) + [Story board](https://app.notion.com/p/3ab7161f126180bdbbaaea9e398f99e9) + [Tech Spec](https://app.notion.com/p/3ab7161f12618029a44bfcbb3f32dd4c)
- **Notion last edited (spec page):** unchanged (view stamp 2026-08-07T16:02:46Z; fetched 2026-08-08)
- **NS-17 AC vs backlog:** identical — no updates required
  - Birth-year 天干 → 祿權科忌 (中州派 default)
  - Stars tagged in chart JSON
  - School setting stored (三合派/custom = Phase 2)
  - Unit tests for all 10 stems
- **New stories in Notion not in backlog:** none (max Story ID still 69; NS-59–69 already present)
- **Current story:** NS-17 (depends_on [] — birth-year 天干 only; reuses major/aux star IDs for tagging)
- **Notion status:** NS-17 → In progress
- **Files inferred (backlog `files` was empty):** `backend/engine/ziwei/sihua.py`, `backend/engine/ziwei/__init__.py`, `backend/engine/data/ziwei_sihua_reference.json`, `backend/engine/tests/test_ziwei_sihua.py`
- **Note:** Default 中州派 table (甲: 廉貞祿/破軍權/武曲科/太陽忌 …). 三合派/custom tables deferred to NS-48; school key stored in serialized `sihua.school`.

## 2026-08-07T16:05Z — Daily sync (NS-16 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-16](https://app.notion.com/p/3ab7161f126181cea6d0e715ad4e724c) + [Story board](https://app.notion.com/p/3ab7161f126180bdbbaaea9e398f99e9) + [Tech Spec](https://app.notion.com/p/3ab7161f12618029a44bfcbb3f32dd4c) + [紫微 Matrix doc](https://app.notion.com/p/3ad7161f126181339e53cdc017d806e0)
- **Notion last edited (spec page):** unchanged (view stamp 2026-08-07T16:02:46Z; fetched 2026-08-07)
- **NS-16 AC vs backlog:** identical — no updates required
  - Place core 輔星: 左輔、右弼、文昌、文曲、天魁、天鉞
  - Place core 煞星: 擎羊、陀羅、火星、鈴星、地空、地劫
  - Document MVP vs Phase 2 雜曜 set
  - Validated against reference engines
- **New stories in Notion not in backlog:** appended **NS-59–NS-69** (engagement + Explore path batch; Story board notes NS-60→67; NS-68/69 added 2026-08-07)
- **Current story:** NS-16 (depends_on [] — uses lunar month + 時辰 + year stem/branch; NS-13/15 provide palace/major context)
- **Notion status:** NS-16 → In progress
- **Files inferred (backlog `files` was empty):** `backend/engine/ziwei/auxiliary_stars.py`, `backend/engine/ziwei/__init__.py`, `backend/engine/data/ziwei_auxiliary_stars_reference.json`, `backend/engine/tests/test_ziwei_auxiliary_stars.py`
- **Note:** Classical 安星訣 — 年月时安辅; 年干安魁鉞/羊陀(via祿存); 年支三合+时安火铃; 亥上起子时安空劫. 祿存 computed for 羊陀 but not in MVP star list (Phase 2 雜曜).

## 2026-08-06T16:05Z — Daily sync (NS-15 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-15](https://app.notion.com/p/3ab7161f12618129822df1dd6a3c33ab) + [Story board](https://app.notion.com/p/3ab7161f126180bdbbaaea9e398f99e9) + [紫微 Matrix doc](https://app.notion.com/p/3ad7161f126181339e53cdc017d806e0)
- **Notion last edited (spec page):** unchanged (view stamp 2026-07-30T09:16:56Z; fetched 2026-08-06)
- **NS-15 AC vs backlog:** identical — no updates required
  - 紫微 position from 五行局 + lunar day lookup
  - 紫微系 + 天府系 sequences correct
  - Snapshot tests: ≥24 reference full charts
  - Deterministic: same inputs → same chart
- **New stories in Notion not in backlog:** none (NS-53–58 already present)
- **Current story:** NS-15 (depends_on [] — NS-14 五行局 completed; uses bureau number + lunar day)
- **Notion status:** NS-15 → In progress
- **Files inferred (backlog `files` was empty):** `backend/engine/ziwei/major_stars.py`, `backend/engine/ziwei/__init__.py`, `backend/engine/data/ziwei_major_stars_reference.json`, `backend/engine/tests/test_ziwei_major_stars.py`
- **Note:** Classical 安紫微 odd/even formula from 寅; 廉貞 offset −8 (隔两位 after 天同). Jordan Matrix mock star lists remain narrative.

## 2026-08-05T16:48Z — Daily sync (NS-14 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-14](https://app.notion.com/p/3ab7161f12618188ac5cd8366685b374) + [Story board](https://app.notion.com/p/3ab7161f126180bdbbaaea9e398f99e9) + [紫微 Matrix doc](https://app.notion.com/p/3ad7161f126181339e53cdc017d806e0)
- **Notion last edited (spec page):** unchanged (view stamp 2026-07-30T09:16:56Z; fetched 2026-08-05)
- **NS-14 AC vs backlog:** identical — no updates required
  - Bureau: 水二局 / 木三局 / 金四局 / 土五局 / 火六局
  - Derived from Life Palace stem-branch rules
  - Unit tests for each bureau type
- **New stories in Notion not in backlog:** none (NS-53–58 already present)
- **Current story:** NS-14 (depends_on [] — NS-13 命宮 completed; uses year stem + ming_gong_position)
- **Notion status:** NS-14 → In progress
- **Files inferred (backlog `files` was empty):** `backend/engine/ziwei/bureau.py`, `backend/engine/ziwei/__init__.py`, `backend/engine/data/ziwei_bureau_reference.json`, `backend/engine/tests/test_ziwei_bureau.py`
- **Note:** Jordan mock `wuxing_ju: 木三局` is product narrative; 戊年命在巳 → 丁巳·沙中土 → **土五局** (classical 納音)

## 2026-08-04T16:05Z — Daily sync (NS-13 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-13](https://app.notion.com/p/3ab7161f126181c2b309e3cafa606f8c) + [Story board](https://app.notion.com/p/3ab7161f126180bdbbaaea9e398f99e9) + [紫微 Matrix doc](https://app.notion.com/p/3ad7161f126181339e53cdc017d806e0)
- **Notion last edited (spec page):** unchanged (view stamp 2026-07-30T09:16:56Z; fetched 2026-08-04)
- **NS-13 AC vs backlog:** identical — no updates required
  - 命宮 from lunar birth month + 時辰
  - 身宮 from lunar birth month + 時辰
  - Remaining 11 palaces arranged in sequence
  - Palace labels: 命宮、兄弟、夫妻、子女、財帛、疾厄、遷移、交友、事業、田宅、福德、父母
  - Golden tests vs reference charts
- **New stories in Notion not in backlog:** none (NS-53–58 already present)
- **Current story:** NS-13 (depends_on [] — calendar deps NS-05/NS-07/NS-08 already completed)
- **Notion status:** NS-13 → In progress
- **Files inferred (backlog `files` was empty):** `backend/engine/ziwei/palaces.py`, `backend/engine/ziwei/__init__.py`, `backend/engine/data/ziwei_palace_reference.json`, `backend/engine/tests/test_ziwei_palaces.py`
- **Note:** Jordan mock `ming_gong_position: 2` is product narrative; engine uses classical 寅起正月 / 逆數生時命宮 (子=0…亥=11)

## 2026-08-02T16:05Z — Daily sync (NS-10 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-10](https://app.notion.com/p/3ab7161f126181e09760ff473792e3b8) + [Story board](https://app.notion.com/p/3ab7161f126180bdbbaaea9e398f99e9) + [Alex Bazi doc](https://app.notion.com/p/3ad7161f12618179aa46da795917aa96)
- **Notion last edited (spec page):** unchanged (view stamp 2026-07-30T09:16:56Z; fetched 2026-08-02)
- **NS-10 AC vs backlog:** identical — no updates required
  - 十神 computed for all stems relative to 日主
  - 五行 ratio scores for visualization
  - 日主強弱 classification with documented rules
  - Unit tests for representative strong/weak day masters
- **New stories in Notion not in backlog:** none (NS-53–58 already present)
- **Current story:** NS-10 (depends_on [] — NS-09 四柱 completed)
- **Notion status:** NS-10 → In progress
- **Files inferred (backlog `files` was empty):** `backend/engine/bazi/ten_gods.py`, `backend/engine/bazi/strength.py`, `backend/engine/tests/test_bazi_ten_gods_strength.py`, chart serializer hooks
- **Note:** Alex product mock day 丙午 remains narrative; engine golden day pillar stays 乙未 (sxtwl). Strength/十神 use engine pillars, not mock JSON.

## 2026-08-01T16:05Z — Daily sync (NS-09 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-09](https://app.notion.com/p/3ab7161f126181ddaa94e1c33e93d337) + [Story board](https://app.notion.com/p/3ab7161f126180bdbbaaea9e398f99e9) + [Alex Bazi doc](https://app.notion.com/p/3ad7161f12618179aa46da795917aa96)
- **Notion last edited (spec page):** unchanged (view stamp 2026-07-30T09:16:56Z; fetched 2026-08-01)
- **NS-09 AC vs backlog:** identical — no updates required
  - Input: solar or lunar birth data + gender + location
  - Output: four pillars with 天干地支
  - Uses 真太陽時 + 節氣 boundaries
  - Validated against ≥20 reference charts
  - JSON schema documented
- **New stories in Notion not in backlog:** none (NS-53–58 already present)
- **Current story:** NS-09 (depends_on [] — calendar deps NS-05…NS-08 already completed)
- **Notion status:** NS-09 → In progress
- **Files inferred (backlog `files` was empty):** `backend/engine/bazi/**`, `backend/engine/data/bazi_*.json`, `backend/engine/tests/test_bazi_chart.py`
- **Note:** Alex product mock day 丙午 remains narrative; engine golden day pillar is 乙未 (sxtwl)

## 2026-07-31T16:05Z — Daily sync (NS-08 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-08](https://app.notion.com/p/3ab7161f126181d893a6e8b2320aa1e4) + [Story board](https://app.notion.com/p/3ab7161f126180bdbbaaea9e398f99e9) + [Alex Bazi doc](https://app.notion.com/p/3ad7161f12618179aa46da795917aa96)
- **Notion last edited (spec page):** unchanged (fetched 2026-07-31; view stamp 2026-07-30T09:16:56Z)
- **NS-08 AC vs backlog:** identical — no updates required
  - Compute year/month/day/hour 干支 from corrected birth datetime
  - 納音五行 lookup available
  - API/serializer returns stems/branches + element colors metadata
  - Shared by 八字 and 紫微 engines
- **New stories in Notion not in backlog:** none (NS-53–58 already present)
- **Current story:** NS-08 (depends_on NS-06 ✅ NS-07 ✅ completed)
- **Notion status:** NS-08 → In progress
- **Note:** Alex Bazi mock JSON lists day 丙午 / hour shift narrative; engine golden tests prefer 壽星/sxtwl + 節氣/五虎遁/五鼠遁 formulas (mock is product copy, not a verified 排盤 snapshot)

## 2026-07-30T16:05Z — Daily sync (NS-07 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-07](https://app.notion.com/p/3ab7161f1261813a8aa4e761874954f5) + [Story board](https://app.notion.com/p/3ab7161f126180bdbbaaea9e398f99e9) + [Alex Bazi doc](https://app.notion.com/p/3ad7161f12618179aa46da795917aa96)
- **Notion last edited (spec page):** unchanged (2026-07-28T09:06:03Z view; fetched 2026-07-30)
- **NS-07 AC vs backlog:** identical — no updates required
  - Given lat/lng + civil time → corrected true solar time
  - Equation of time + longitude offset applied
  - Timezone at birth handled (no DST mis-application for historical dates)
  - Unit tests for known cities (e.g. Taipei, HK, Singapore)
- **New stories in Notion not in backlog:** none (NS-53–58 already present)
- **Current story:** NS-07 (depends_on NS-05 ✅ completed)
- **Notion status:** NS-07 → In progress
- **Golden fixture note:** Alex HK 1992-07-18 14:05 @ 114.17°E — longitude component ≈ −23m (product narrative); full TST also applies Equation of Time

## 2026-07-30T09:25Z — Daily sync (NS-06 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-06](https://app.notion.com/p/3ab7161f12618142bcfcd76be7c42f00) + [Story board](https://app.notion.com/p/3ab7161f126180bdbbaaea9e398f99e9)
- **Notion last edited (spec page):** unchanged (product pillars same); Story board updated 2026-07-30 with dual-engine delivery slice
- **NS-06 AC vs backlog:** identical — no updates required
  - All 24 節氣 computed with minute precision for 1900–2100
  - Month pillar uses 節 (not 中氣) boundary
  - Golden tests vs known reference times
  - Document algorithm source (壽星萬年曆 or equivalent)
- **New stories in Notion not in backlog:** **NS-53 … NS-58** appended (TST API, Bazi matrix/LLM, ZWDS palaces/stars/LLM)
- **Current story:** NS-06 (depends_on NS-05 ✅ completed)
- **Notion status:** NS-06 → In progress


## 2026-07-30T08:57Z — Daily sync (NS-05 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-05](https://app.notion.com/p/3ab7161f1261810eb3ccc37851b16dde) + [Story board](https://app.notion.com/p/3ab7161f126180bdbbaaea9e398f99e9)
- **Notion last edited (spec page):** 2026-07-28T09:06:03Z (unchanged)
- **NS-05 AC vs backlog:** identical — no updates required
  - Convert Gregorian ↔ Lunar for 1900–2100
  - Leap months handled correctly
  - Cross-validated against ≥2 reference libraries / known dates
  - Unit tests cover edge cases (year boundaries, leap months)
  - Shared module used by both engines
- **New stories in Notion not in backlog:** none
- **Current story:** NS-05 (depends_on NS-03 ✅ completed)
- **Notion status:** NS-05 → In progress

## 2026-07-30T03:41Z — Daily sync (NS-03 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-03](https://app.notion.com/p/3ab7161f126181008881ccdff5fc984e) + [Story board](https://app.notion.com/p/3ab7161f126180bdbbaaea9e398f99e9)
- **Notion last edited (spec page):** 2026-07-28T09:06:03Z (unchanged)
- **NS-03 AC vs backlog:** identical — no updates required
- **New stories in Notion not in backlog:** none
- **Current story:** NS-03 (depends_on NS-02 ✅ completed)

## 2026-07-30 — Initial sync (first automation run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [Story board](https://app.notion.com/p/3ab7161f126180bdbbaaea9e398f99e9) + [北辰 Development Stories](collection://3ab7161f-1261-8003-ab0f-000bb8f0ac2c)
- **Notion last edited (spec page):** 2026-07-28T09:06:03Z
- **Local `stories/`:** did not exist — created `backlog.json`, `tracker.json`, `completed.md`, `blocked.md`, `ideas.md`
- **Stories imported:** 52 (NS-01 … NS-52)
- **Order:** Notion recommended build order (Phase 0 engines first), not numeric-only
- **Status vs Notion:**
  - NS-01 = Done in Notion → `completed` locally
  - NS-02 … NS-52 = Not started → current story **NS-02**
- **Locked decisions confirmed:** SwiftUI (not RN) · dual 八字+紫微 · 水墨 · $7.99/mo
- **No acceptance-criteria diffs** (first import)
## 2026-10-28T16:04Z — Daily sync (NS-92 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-92](https://app.notion.com/p/3c07161f12618176bf14f3da784c7ab9) + [Stories DB](collection://3ab7161f-1261-8003-ab0f-000bb8f0ac2c)
- **Notion last edited (spec page):** 2026-08-10T07:49:09.840Z (unchanged vs backlog)
- **NS-92 page last edited:** 2026-08-18T16:02:22.921Z (unchanged)
- **NS-92 AC vs backlog:** identical — no AC text updates required
  - Post-reveal climax: 日主·命宮 + one agency sentence + 「看今日指引」
  - Primary → free 每日 (NS-32); never paywall-first / empty Home / forced friends
  - Secondary 「稍後再說」 quieter; no OS notification / hard paywall (pairs NS-93 / NS-86)
  - Agency/wellness copy; dual grids optional drill-down
  - Analytics: `onboarding_wow_shown`, `onboarding_to_daily_tap`, `onboarding_wow_skipped_secondary`
- **Dependency fix:** Notion lists NS-93 as *pairs with* (soft), not a hard gate — removed `NS-93` from `depends_on` to break circular NS-92↔NS-93 block. Hard deps NS-22/23/24/26/25/32/50 all ✅
- **New stories in Notion not in backlog:** **NS-226**, **NS-227**, **NS-228**, **NS-229** appended
- **Current story:** NS-92
- **Notion status:** NS-92 → In progress
- **Inferred files:** OnboardingClimax model + OnboardingClimaxView; OnboardingView climax step; DualChartReveal continue → climax; analytics; XCTest + Linux smoke

## 2026-10-31T16:10Z — Daily sync (NS-95 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-95](https://app.notion.com/p/3c17161f1261811091a7ce03cce70fd5) + [Stories DB](collection://3ab7161f-1261-8003-ab0f-000bb8f0ac2c)
- **Notion last edited (spec page):** 2026-08-10T07:49:09.840Z (unchanged vs backlog)
- **NS-95 page last edited:** 2026-08-19T16:07:14.742Z (unchanged)
- **NS-95 AC vs backlog:** identical — no AC text updates required
  - Daily insight ≤3 term chips; unmarked prose readable
  - Chip → 「這是什麼」 sheet (≤120字 + 「在你盤上」 + optional 「學多一點」)
  - Reuse NS-69 `glossary_key` / NS-68 module routing; calm stub 「之後會補上」
  - No auto-chain / unread badges / first-sheet paywall; VoiceOver 「這是什麼：{term}」
  - Analytics: `daily_term_chip_tap`, `daily_term_sheet_dismiss`, `daily_term_to_explore`
- **New stories in Notion not in backlog:** none (max still NS-233)
- **Current story:** NS-95 (deps NS-32/40/69/47/68/78/38 all ✅)
- **Notion status:** NS-95 → In progress
- **Inferred files:** DailyTermChip model + ChipRow + ExplainSheet; DailyHomeView wire; analytics; XCTest + Linux smoke

## 2026-11-01T16:06Z — Daily sync (NS-96 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-96](https://app.notion.com/p/3c37161f1261816bacb8ea75a60c19c0) + [Stories DB](collection://3ab7161f-1261-8003-ab0f-000bb8f0ac2c)
- **Notion last edited (spec page):** 2026-08-10T07:49:09.840Z (unchanged vs backlog)
- **NS-96 page last edited:** 2026-08-21T16:04:33.881Z (unchanged)
- **NS-96 AC vs backlog:** identical — no AC text updates required
  - Soft education once after first Daily value (prefer 「今日已讀」); never cold-launch before value; skip if active widget / Pause
  - Sheet: 日主·命宮 + 「把今日指引放在桌面」 + ≤2 steps + 「我知道了」/「稍後」
  - Lock + Home optional; teaser depth only; no Live Activities / FOMO / streak
  - Analytics: `widget_edu_shown`, `widget_edu_dismiss`, `widget_edu_done` (+ optional `widget_installed`)
- **New stories in Notion not in backlog:** **NS-234**, **NS-235** appended
- **Current story:** NS-96 (deps NS-62/78/63/70/50 all ✅)
- **Notion status:** NS-96 → In progress
- **Inferred files:** WidgetInstallEducation model + sheet; DailyHomeView wire after ritual; analytics; XCTest + Linux smoke

## 2026-11-03T16:05Z — Daily sync (NS-98 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-98](https://app.notion.com/p/3c47161f1261814d98d9d485a0cc1b8b) + [Stories DB](collection://3ab7161f-1261-8003-ab0f-000bb8f0ac2c)
- **Notion last edited (spec page):** 2026-08-10T07:49:09.840Z (unchanged vs backlog)
- **NS-98 page last edited:** 2026-08-22T16:03:43.405Z (unchanged)
- **NS-98 AC vs backlog:** identical — no AC text updates required
  - Same-day re-open after `morning_ritual_complete` → 「已收到」 glance (not unread stack)
  - Identity + one-line takeaway + soft copy; 「展開今日」 only; no auto-expand
  - No streak / finish-guilt / missed badges / paywall
  - Deep-link section still expands; after dismiss → glance if complete
  - Midnight clears via NS-78 day key; analytics `same_day_reopen_glance` + `expanded`
  - Offline cached takeaway when available
- **New stories in Notion not in backlog:** **NS-238**, **NS-239**, **NS-240**, **NS-241** appended
- **Current story:** NS-98 (deps NS-78/77/32/74/63/50/62 all ✅)
- **Notion status:** NS-98 → In progress
- **Inferred files:** SameDayReopenGlance model + view; DailyHomeView wire; AppNavigationStore section deep-link; analytics; XCTest + Linux smoke
## 2026-11-08T16:10Z — Daily sync (NS-103 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-103](https://app.notion.com/p/3c77161f126181baa010e6d8458f0cfe) + [Stories DB](collection://3ab7161f-1261-8003-ab0f-000bb8f0ac2c)
- **Notion last edited (spec page):** 2026-08-10T07:49:09.840Z (unchanged vs backlog)
- **NS-103 page last edited:** 2026-08-25T16:06:13.257Z (unchanged)
- **NS-103 AC vs backlog:** identical — no AC text updates required
  - Affordance: 「分享今日一句」 / 「複製」 with clear 繁中 labels
  - Actions: system share sheet + copy; same text contract
  - Payload: optional identity + one guidance sentence (± one support line); exclude meters / 宜忌 / provenance / Premium URLs
  - Placement: Daily when lead loaded; never blocks NS-99 skim; never auto-prompt on open / 「今日已讀」
  - Ban list: 大凶/FOMO, medical-financial, “你再不…”, superstition marketplace links
  - No share-to-unlock; no punitive “haven’t shared” UI
  - Analytics: `daily_soft_share_tap`, `daily_soft_share_copy`, `daily_soft_share_complete`
  - Handoff: IG Stories / branded card = NS-46 only
- **Dependencies:** NS-32 ✅, NS-74 ✅, NS-99 ✅, NS-78 ✅, NS-46 ✅, NS-101 ✅, NS-50 ✅
- **New stories in Notion not in backlog:** **NS-248**, **NS-249** appended
- **Current story:** NS-103
- **Notion status:** NS-103 → In progress
- **Inferred files:** DailySoftShare + DailySoftShareBar; DailyHomeView wire; AnalyticsEvent/Service; XCTest + Linux smoke

---

## 2026-11-10T16:05Z — Daily sync (NS-105 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-105](https://app.notion.com/p/3c87161f1261818dba6deba44fe38ed8) + [Stories DB](collection://3ab7161f-1261-8003-ab0f-000bb8f0ac2c)
- **Notion last edited (spec page):** 2026-08-10T07:49:09.840Z (unchanged vs backlog)
- **NS-105 page last edited:** 2026-08-26T16:03:37.878Z (unchanged)
- **NS-105 AC vs backlog:** identical — no AC text updates required
  - Primary UI: dual non-casino soft bars / weather labels 順暢·留意·可練習 for 八字 + 紫微 — not a giant 0–100 fate ring hero
  - Headline + 2–4 factor bullets as 「相處節奏 / 可練習的溝通」; never 「不合婚 / 大凶 / 不宜往來」
  - Numeric overall demoted behind 「細節」; never sort/rank friends on Home or push
  - Lens switch (NS-91) reweights without pass/fail verdict
  - Free 1-friend MVP shows full dual presentation (no paywall hiding “bad news”)
  - Analytics: `hepan_score_view`, `hepan_score_detail_expand`
  - 繁中 primary; English secondary optional
- **Dependencies:** NS-36 ✅, NS-35 ✅, NS-91 ✅, NS-67 ✅, NS-40 ✅
- **New stories in Notion not in backlog:** **NS-252**, **NS-253** appended
- **Current story:** NS-105
- **Notion status:** NS-105 → In progress
- **Inferred files:** HepanRhythmScore + HepanRhythmScoreView; HepanRelationshipLens copy soften; MatchHomeView wire; AnalyticsEvent/Service; XCTest + Linux smoke

---

---

## 2026-11-11T16:05:49Z — Daily sync (NS-106 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-106](https://app.notion.com/p/3c97161f12618142aa5bd15baadde7cb) + [Stories DB](collection://3ab7161f-1261-8003-ab0f-000bb8f0ac2c)
- **Notion last edited (spec page):** 2026-08-10T07:49:09.840Z (unchanged vs backlog)
- **NS-106 page last edited:** 2026-08-27T16:04:11.301Z
- **NS-106 AC vs backlog:** identical — no AC text updates required
  - Persist `in_progress_lesson_id` + `step_index` (+ optional scroll offset) before 「學完了」
  - Explore open / NS-94 path-progress: primary 「接著上次」; secondary 「從頭再看」 resets step 0 for that module
  - Cleared on 「學完了」 or explicit 「不繼續了」 (never FOMO auto-expire)
  - Max one in-progress pointer — no unfinished queue / red-dot badge count
  - 繁中 primary / EN secondary; 水墨; no XP / streak / leaderboard
  - Analytics: `explore_resume_shown`, `explore_resume_tap`, `explore_restart_tap`
  - Banned: unfinished guilt, unread red dots, punitive missed-day, paywall before resume
- **Dependencies:** NS-68 ✅, NS-94 ✅, NS-25 ✅, NS-50 ✅
- **New stories in Notion not in backlog:** **NS-254**, **NS-255** appended
- **Current story:** NS-106
- **Notion status:** NS-106 → In progress
- **Inferred files:** ExploreLessonResume; ExploreLessonView/Landing/Home wire; AnalyticsEvent/Service; XCTest + Linux smoke

## 2026-11-12T16:05:00Z — Daily sync (NS-107 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-107](https://app.notion.com/p/3c97161f12618130a366fda5b055f510) + [Stories DB](collection://3ab7161f-1261-8003-ab0f-000bb8f0ac2c)
- **Notion last edited (spec page):** 2026-08-10T07:49:09.840Z (unchanged vs backlog)
- **NS-107 page last edited:** 2026-08-27T16:04:11.301Z (unchanged)
- **NS-107 AC vs backlog:** identical — no AC text updates required
  - Optional locate schema `{ system, target_key, hint_zh, hint_en }`
  - Mini chart one highlight; wrong tap gentle hint; 「找到了」 / 「先略過」; skip still allows 「學完了」
  - Optional 「另一盤怎麼說」 ≤1 / lesson when dual mapping exists; finite ≤60s peek
  - No XP / timed races / leaderboards / score-as-grade
  - Analytics: `explore_locate_shown`, `explore_locate_success`, `explore_locate_skip`, `explore_locate_dual_peek`
  - Banned: force both systems, paywall before locate, FOMO “others found it,” casino streak
- **Dependencies:** NS-68 ✅, NS-28 ✅, NS-29 ✅, NS-69 ✅
- **New stories in Notion not in backlog:** **NS-256**, **NS-257** appended
- **Current story:** NS-107
- **Notion status:** NS-107 → In progress
- **Inferred files:** ExploreLocatePractice + View; ExplorePathModule/LessonResume/LessonView wire; AnalyticsEvent/Service; modules.json; XCTest + Linux smoke


## 2026-11-14T16:03:42Z — Daily sync (NS-109 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-109](https://app.notion.com/p/3ca7161f12618181abd9eb2087325ed2) + [Stories DB](collection://3ab7161f-1261-8003-ab0f-000bb8f0ac2c)
- **Notion last edited (spec page):** 2026-08-10T07:49:09.840Z (unchanged vs backlog)
- **NS-109 page last edited:** 2026-08-28T16:10:25.186Z (unchanged)
- **NS-109 AC vs backlog:** identical — no AC text updates required
  - Guest onboarding / first Daily never requires Sign in with Apple
  - Soft sheet once after first Daily value (「今日已讀」); stagger after NS-86 before NS-96/104
  - Benefit copy 「登入以同步與備份你的命盤」; 繁中 primary; no FOMO / paywall / OS notification dialog
  - 「使用 Apple 登入」 → NS-04 coordinator; 「稍後」 → `appleSoftAskDeferred = true`
  - Skip when valid Apple session; re-ask only via intentional Profile Sign In
  - Analytics: `auth_soft_ask_shown`, `auth_soft_ask_accepted`, `auth_soft_ask_deferred`
- **Dependencies:** NS-04 ✅, NS-22 ✅, NS-92 ✅, NS-32 ✅, NS-78 ✅, NS-76 ✅, NS-50 ✅
- **New stories in Notion not in backlog:** **NS-260**, **NS-261** appended
- **Current story:** NS-109
- **Notion status:** NS-109 → In progress
- **Inferred files:** AuthSoftAsk + AuthSoftAskSheet; DailyHomeView wire; AnalyticsEvent/Service; XCTest + Linux smoke

## 2026-11-19T16:08:20Z — Daily sync (NS-114 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-114](https://app.notion.com/p/3cd7161f126181248511e15f975bebe2) + [Stories DB](collection://3ab7161f-1261-8003-ab0f-000bb8f0ac2c)
- **Notion last edited (spec page):** 2026-08-10T07:49:09.840Z (unchanged vs backlog)
- **NS-114 page last edited:** 2026-08-31T16:06:54.994Z (unchanged)
- **NS-114 AC vs backlog:** identical — no AC text updates required
  - Ignore signal: dismissed OR delivered + no daily_open / 「今日已讀」 before next window
  - After N=3 consecutive ignores → `push_cooldown`; cancel pending morning; skip remote morning
  - One calm notice: 「提醒先歇一下。你回來時，我們再輕輕接上。」
  - Exit on daily_open / Profile notifications / master toggle; resume NS-87 clock; no backlog
  - Precedence: Pause → mute → quiet hours → already-done → cooldown → send
  - Cooldown ≠ OS denied / soft-ask; Profile 「晨間提醒：暫時休息中」 + 「恢復提醒」
  - Analytics: `push_ignore_streak`, `push_cooldown_entered`, `push_cooldown_exited`, `push_opt_out`
  - Evening independent; NS-101 payload on resume
- **Dependencies:** NS-61 ✅, NS-34 ✅, NS-75 ✅, NS-87 ✅, NS-100 ✅, NS-70 ✅, NS-50 ✅, NS-101 ✅
- **New stories in Notion not in backlog:** **NS-270**, **NS-271** appended
- **Current story:** NS-114
- **Notion status:** NS-114 → In progress
- **Inferred files:** PushCooldown; DailyReminderScheduler / NorthStarApp / DailyHome / Profile wire; Analytics; push_cadence/dispatch/API; XCTest + Linux smoke

## 2026-11-23T16:03:03Z — Daily sync (NS-118 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-118](https://app.notion.com/p/3cf7161f126181d0ad78f33ee1f13e0a) + [Stories DB](collection://3ab7161f-1261-8003-ab0f-000bb8f0ac2c)
- **Notion last edited (spec page):** 2026-08-10T07:49:09.840Z (unchanged vs backlog)
- **NS-118 page last edited:** 2026-09-02T16:03:49.210Z
- **NS-118 AC vs backlog:** expanded to match Notion story page (day-bound block, finite 「今日已收」, ≤1 list highlight, ban FOMO/push, free MVP, analytics)
  - Accepted friendship detail: 「今日相處」 lead + ≤1 agency tip (繁中 primary)
  - Local `calendar_day` pair key; midnight / NS-113 rollover refresh
  - Dual-system 八字流日 × 紫微流日 under NS-91 lens; ban 大凶 / 不宜往來
  - Finite close → 「今日已收」; same-day reopen is calm glance
  - List: at most one dismissible today highlight; no red badges / FOMO counts
  - No friend-fortune push / streak counters; free 1-friend full glance
  - Analytics: `hepan_today_view`, `hepan_today_complete`, `hepan_today_list_highlight_dismiss`
- **Dependencies:** NS-35 ✅, NS-36 ✅, NS-32 ✅, NS-33 ✅, NS-91 ✅, NS-67 ✅, NS-105 ✅, NS-113 ✅, NS-40 ✅
- **New stories in Notion not in backlog:** **NS-278**, **NS-279** appended
- **Current story:** NS-118
- **Notion status:** NS-118 → In progress
- **Inferred files:** HepanTodayGlance + View; MatchHomeView wire; AnalyticsEvent/Service; XCTest + Linux smoke

## 2026-11-25T16:04:43Z — Daily sync (NS-120 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-120](https://app.notion.com/p/3d07161f126181b9b36bf0a5925de07a) + [Stories DB](collection://3ab7161f-1261-8003-ab0f-000bb8f0ac2c)
- **Notion last edited (spec page):** 2026-08-10T07:49:09.840Z (unchanged vs backlog)
- **NS-120 page last edited:** 2026-09-03T16:04:27.572Z
- **NS-120 AC vs backlog:** expanded to match Notion story page (finite 3-turn session, free 1 / premium 5 daily, ≤120 words, offline fallback, topic telemetry)
  - Entry after Explore lesson or chart tap-explain: 「問問你的盤」 + placeholder 「這對我來說代表什麼？」
  - Chart-grounded citations (日主/命宮/palace/pillar); no hallucinated placements
  - Max 3 turns → calm 「先消化一下，明天再來」
  - Free 1/day · Premium 5/day; 繁中 primary; ban medical/legal/fear
  - Offline canned educational fallback; missing data → Explore lesson nudge
  - Analytics: chart_qa_* topic telemetry outside coreFunnel
- **Dependencies:** NS-38 ✅, NS-95 ✅, NS-68 ✅, NS-10 ✅, NS-11 ✅
- **New stories in Notion not in backlog:** **NS-282**, **NS-283** appended
- **Current story:** NS-120
- **Notion status:** NS-120 → In progress
- **Inferred files:** ChartQASession + ChartQAPanelView; chart_qa AI/API/rate-limit; wire ExploreLesson/InterpretationCard/DailyTermExplain; Analytics; XCTest + Linux smoke

## 2026-11-26T16:10:00Z — Daily sync (NS-121 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-121](https://app.notion.com/p/3d07161f126181b78e6effd6a09d6c9f) + [Stories DB](collection://3ab7161f-1261-8003-ab0f-000bb8f0ac2c)
- **Notion last edited (spec page):** 2026-08-10T07:49:09.840Z (unchanged vs backlog)
- **NS-121 page last edited:** 2026-09-03T16:04:27.572Z
- **NS-121 AC vs backlog:** expanded to match Notion story page (adjacent chart-linked teaser, bookmark≠auto-start, farewell fallback, max one, no XP/streak)
  - After 「學完了」: single 「下一個好奇」 card
  - Chart placement → next NS-68 lesson (命宮 / 日主 / 月柱 bridges)
  - Dismissible; 「明天來看看」 bookmarks only — never auto-starts
  - No distinctive placement → 「明天見」 farewell
  - Max one nudge per completed lesson; no stack / unread queue
  - No XP / streak / leaderboard; 繁中 primary
- **Dependencies:** NS-68 ✅, NS-10 ✅, NS-11 ✅, NS-69 ✅
- **New stories in Notion not in backlog:** **NS-284** appended
- **Current story:** NS-121
- **Notion status:** NS-121 → In progress
- **Inferred files:** ExploreNextCuriosity + View; ExplorePathModule/Lesson/Home wire; Analytics; XCTest + Linux smoke

## 2026-12-05T16:04:06Z — Daily sync (NS-130 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-130](https://app.notion.com/p/3d57161f12618145aefbea1a60ed220b) + [Stories DB](collection://3ab7161f-1261-8003-ab0f-000bb8f0ac2c)
- **Notion last edited (spec page):** 2026-08-10T07:49:09.840Z (unchanged vs backlog)
- **NS-130 page last edited:** 2026-09-08T16:04:47.898Z (unchanged vs prior sync intent)
- **NS-130 AC vs backlog:** identical — no AC text updates required
  - Compact 「今天我關心」 picker below lead / near score weather; never blocks 「今日一句」
  - Domains = shipped meter set (事業/感情/體力/心情); document Spec 財運/健康 mapping
  - Default = NS-88 engine focus; user override day-keyed (NS-113/NS-128 ritual date)
  - Override → primary emphasis + why-line + optional 宜忌 reorder; other meters secondary
  - Does not rewrite 「今日一句」 into FOMO / domain paywall bait
  - No streak / XP / wrong-focus guilt; no push nag
  - Free: picker + focus domain readable (NS-116 / NS-42)
  - Analytics: `daily_focus_lens_shown`, `daily_focus_lens_changed`, `daily_focus_lens_domain={…}`
- **Dependencies:** NS-88 ✅, NS-89 ✅, NS-99 ✅, NS-113 ✅, NS-128 ✅, NS-50 ✅, NS-42 ✅
- **New stories in Notion not in backlog:** **NS-302**, **NS-303** appended
- **Current story:** NS-130
- **Notion status:** NS-130 → In progress
- **Inferred files:** DailyFocusLens + Picker; DailyWeatherScore/AgencyOption override hooks; DailyHomeView wire; Analytics; XCTest + Linux smoke
## 2026-12-07T16:10:00Z — Daily sync (NS-132 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-132](https://app.notion.com/p/3d67161f1261812abfb7e3604d3d5506) + [Stories DB](collection://3ab7161f-1261-8003-ab0f-000bb8f0ac2c)
- **Notion last edited (spec page):** 2026-08-10T07:49:09.840Z (unchanged vs backlog)
- **NS-132 page last edited:** 2026-09-09T16:17:03.762Z
- **NS-132 AC vs backlog:** match Notion story page — invitee calm land → personal wow → informed accept; 友情 default; NS-119 summary scope; NS-90 accept; no Contacts/Notification mid-flow; analytics `hepan_invitee_land_open|wow_shown|accept|defer`
- **Dependencies:** NS-90 ✅, NS-35 ✅, NS-63 ✅, NS-92 ✅, NS-119 ✅, NS-93 ✅, NS-104 ✅
- **New stories in Notion not in backlog:** **NS-306**, **NS-307** appended (Stories DB count 308 / max Story ID 308 → Name NS-307)
- **Current story:** NS-132
- **Notion status:** NS-132 → In progress
- **Inferred files:** HepanInviteeLand; HepanInviteeLandView; AppNavigationStore deep link; MatchHomeView cover; Analytics; XCTest + Linux smoke

---

## 2026-12-12T16:02:31Z — Daily sync (NS-137 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-137](https://app.notion.com/p/3d87161f1261814685b7ff21c3228027) + [Stories DB](collection://3ab7161f-1261-8003-ab0f-000bb8f0ac2c)
- **Notion last edited (spec page):** 2026-08-10T07:49:09.840Z (unchanged vs backlog)
- **NS-137 page last edited:** 2026-09-11T16:04:05.780Z
- **NS-137 AC vs backlog:** aligned to Notion story page (exact why-copy; CLLocation not required; optional GPS; skip honesty + placePrecision; analytics onboarding_city_*)
- **Dependencies:** NS-22 ✅, NS-23 ✅, NS-108 ✅, NS-122 ✅, NS-123 ✅, NS-50 ✅
- **New stories in Notion not in backlog:** **NS-316**, **NS-317** appended (Stories DB Name NS-316/317; Story ID column offset +1)
- **Current story:** NS-137
- **Notion status:** NS-137 → In progress
- **Inferred files:** OnboardingCityWhy + BirthPlacePrecision; BirthCity unknown/nearest; CitySearchField; OnboardingView city step; draft/profile placePrecision; Analytics; XCTest + Linux smoke

## 2026-12-15T16:02:01Z — Daily sync (NS-140 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-140](https://app.notion.com/p/3da7161f12618138a7c0f12c4cab4327) + [Stories DB](collection://3ab7161f-1261-8003-ab0f-000bb8f0ac2c)
- **Notion last edited (spec page):** 2026-08-10T07:49:09.840Z (unchanged vs backlog)
- **NS-140 page last edited:** 2026-09-13T16:05:21.015Z
- **NS-140 AC vs backlog:** match Notion story page — optional ≤40字/≤80EN seed; evening + soft-sheet entry; one-shot 「昨夜所念」 morning line; settings clear; analytics length bucket only
- **Dependencies:** NS-60 ✅, NS-77 ✅, NS-99 ✅, NS-63 ✅, NS-78 ✅, NS-66 ✅, NS-111 ✅
- **New stories in Notion not in backlog:** none (Stories DB max Name NS-323 / Story ID 324)
- **Current story:** NS-140
- **Notion status:** NS-140 → In progress
- **Inferred files:** MorningSeed + Banner/Sheet/Editor; EveningWindDownCard seed field; DailyHomeView/ProfileView wire; Analytics; XCTest + Linux smoke

## 2026-12-20T16:07:44Z — Daily sync (NS-145 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-145](https://app.notion.com/p/3dc7161f1261816f982be0b06838f2f2) + [Stories DB](collection://3ab7161f-1261-8003-ab0f-000bb8f0ac2c)
- **Notion last edited (spec page):** 2026-08-10T07:49:09.840Z (unchanged vs backlog)
- **NS-145 page last edited:** 2026-09-15T16:16:41.954Z
- **NS-145 AC vs backlog:** match Notion story page — 「這句留下」/「已留下」; bookmarkedDailyLine + day-key; private local; same-day glance once; no streak/XP/FOMO push; evening optional context ≠ NS-140 seed; free tier; analytics daily_line_bookmark_set|cleared|reshown
- **Dependencies:** NS-99 ✅, NS-98 ✅, NS-113 ✅, NS-66 ✅, NS-140 ✅, NS-103 ✅, NS-50 ✅, NS-78 ✅
- **New stories in Notion not in backlog:** **NS-332**, **NS-333**, **NS-334**, **NS-335** appended (Stories DB Name NS-332–335; Story ID column offset +1)
- **Current story:** NS-145
- **Notion status:** NS-145 → In progress
- **Inferred files:** DailyLineBookmark + Control/Crumb; SameDayReopenGlanceView kept line; EveningWindDownCard context; DailyHomeView wire; Analytics; XCTest + Linux smoke
## 2026-12-23T16:05:00Z — Daily sync (NS-148 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-148](https://app.notion.com/p/3df7161f12618153804bfa94a0117ec2) + [Stories DB](collection://3ab7161f-1261-8003-ab0f-000bb8f0ac2c)
- **Notion last edited (spec page):** 2026-08-10T07:49:09.840Z (unchanged vs backlog)
- **NS-148 page last edited:** 2026-09-18T16:21:30.343Z
- **NS-148 AC vs backlog:** aligned to Notion — finite 4 theme cards (事業/財運/感情/身心); 白話 question + 八字怎麼說 · 紫微怎麼說 ≤60 words; 「想學再說」 NS-134 natal-tied 術語; primary 「在你的盤上看看」 NS-69 handoff; secondary Daily; no ranking systems; finite session + optional post-close nudge; telemetry bridge open → complete → chart toggle; ban fear FOMO / 不合注定 / guarantees
- **Dependencies:** NS-47 ✅, NS-134 ✅, NS-69 ✅, NS-68 ✅ (soft: NS-102, NS-94)
- **New stories in Notion not in backlog:** **NS-340**, **NS-341** appended (Stories DB Name NS-340/NS-341; Story ID column offset +1)
- **Current story:** NS-148
- **Notion status:** NS-148 → In progress
- **Inferred files:** DualThemeBridge; DualThemeBridgeView; ExploreHomeView entry; ChartExploreHandoffStore prepare; Analytics; XCTest + Linux smoke


## 2026-12-30T16:02:13Z — Daily sync (NS-155 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-155](https://app.notion.com/p/3e27161f126181b6b082daf31475aab6) + [Stories DB](collection://3ab7161f-1261-8003-ab0f-000bb8f0ac2c)
- **Notion last edited (spec page):** 2026-08-10T07:49:09.840Z (unchanged vs backlog)
- **NS-155 page last edited:** 2026-09-21T16:04:50.354Z
- **NS-155 AC vs backlog:** match Notion story page — persist ritual_phase ∈ {stage_a, stage_b, complete} + optional scroll_y + updated_at; same-day Stage B resume + soft 「接著剛才」 chip (≤4s / tap dismiss); no Stage A settle replay; Stage A-only stays Stage A; complete → NS-98; day rollover clears; ban guilt copy; analytics morning_mid_resume*; Reduce Motion skips chip animation
- **Dependencies:** NS-141 ✅, NS-78 ✅, NS-98 ✅, NS-113 ✅
- **New stories in Notion not in backlog:** **NS-352**, **NS-353** appended (Stories DB Name NS-352/353; Story ID column offset +1)
- **Current story:** NS-155
- **Notion status:** NS-155 → In progress
- **Inferred files:** MorningMidResume + Chip; MorningRevealCoordinator/DailyHomeView wire; Analytics; XCTest + Linux smoke

## 2027-01-02T16:08:13Z — Daily sync (NS-158 run)

- **Source:** [Product Spec](https://app.notion.com/p/3ab7161f12618079bb2cff26f24207c1) + [NS-158](https://app.notion.com/p/3e47161f12618151901ed5ec107b80ee) + [Stories DB](collection://3ab7161f-1261-8003-ab0f-000bb8f0ac2c)
- **Notion last edited (spec page):** 2026-08-10T07:49:09.840Z (unchanged vs backlog)
- **NS-158 page last edited:** 2026-09-23T16:05:09.725Z
- **NS-158 AC vs backlog:** match Notion story page — 「落實」 on 可選 only; cap 1/day; ban 記得完成/錯過宜事/打卡; day-key rollover; 「先不帶」; free tier; analytics daily_carry_set|cleared|glance_shown; hard-day still allows gentle 可選 carry
- **Dependencies:** NS-89 ✅, NS-32 ✅, NS-74 ✅
- **New stories in Notion not in backlog:** **NS-358**, **NS-359** appended (Stories DB Name NS-358/NS-359; Story ID column offset +1)
- **Current story:** NS-158
- **Notion status:** NS-158 → In progress
- **Inferred files:** DailyCarry + DailyCarryChip/Crumb; DailyAgencyOptionsView; DailyHomeView/SameDayReopenGlanceView wire; Analytics; XCTest + Linux smoke
