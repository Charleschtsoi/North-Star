import Foundation

/// App-wide analytics facade (NS-50).
///
/// Call sites use `AnalyticsService.shared.track(...)` so providers can be swapped
/// in tests via `AnalyticsService.install(_:)`.
@MainActor
final class AnalyticsService {
    static let shared = AnalyticsService()

    private(set) var client: AnalyticsClient
    private var sessionProperties: [String: String] = [:]

    private init(client: AnalyticsClient = NoOpAnalyticsClient()) {
        self.client = client
    }

    /// Replace the active client (tests / app bootstrap).
    static func install(_ client: AnalyticsClient) {
        shared.client = client
    }

    /// Bootstrap Mixpanel (or console fallback) from Info.plist / environment.
    static func bootstrap(bundle: Bundle = .main, stage: String) {
        let token = bundle.mixpanelToken
        var clients: [AnalyticsClient] = []
        if !token.isEmpty {
            clients.append(MixpanelHTTPClient(token: token))
        }
#if DEBUG
        clients.append(ConsoleAnalyticsClient())
#endif
        if clients.isEmpty {
            clients.append(NoOpAnalyticsClient())
        }
        let composite = CompositeAnalyticsClient(clients: clients)
        install(composite)
        shared.sessionProperties = [
            "app": "北辰",
            "stage": stage,
            "platform": "ios",
        ]
    }

    var providerName: String { client.providerName }
    var isRemoteWired: Bool { client.isRemoteWired }

    func track(_ event: AnalyticsEvent, _ properties: [String: String] = [:]) {
        var merged = sessionProperties
        for (key, value) in properties {
            merged[key] = value
        }
        client.track(event: event, properties: merged)
    }

    func identify(userId: String, traits: [String: String] = [:]) {
        client.identify(userId: userId, traits: traits)
    }

    func reset() {
        client.reset()
    }

    // MARK: - Typed funnel helpers (call sites stay one-liners)

    func trackSignup(userId: String, isNew: Bool) {
        identify(userId: userId, traits: ["locale": "zh-Hant"])
        track(.signup, ["user_id": userId, "is_new": isNew ? "true" : "false"])
    }

    func trackBirthSubmit(calendarKind: String, precision: String) {
        track(.birthSubmit, [
            "calendar_kind": calendarKind,
            "birth_time_precision": precision,
        ])
    }

    func trackChartView(system: ChartSystem) {
        switch system {
        case .bazi:
            track(.chartViewBazi, ["system": "bazi"])
        case .ziwei:
            track(.chartViewZiwei, ["system": "ziwei"])
        }
    }

    func trackDailyOpen(source: String = "tab", payloadSource: String? = nil) {
        var props: [String: String] = ["source": source]
        // NS-101 — push → daily_open carries payload_source=jin_yi_ju.
        if let payloadSource, !payloadSource.isEmpty {
            props["payload_source"] = payloadSource
        }
        track(.dailyOpen, props)
    }

    /// NS-101 — lock-screen / notification tap before Daily opens.
    func trackPushTapped(
        dayKey: String?,
        slot: String = "morning",
        payloadSource: String = PushPayloadBuilder.payloadSource
    ) {
        var props: [String: String] = [
            "slot": slot,
            "payload_source": payloadSource,
            "destination": "daily",
            "timezone": TimeZone.current.identifier,
        ]
        if let dayKey, !dayKey.isEmpty {
            props["day_key"] = dayKey
        }
        track(.pushTapped, props)
    }

    func trackPushOptIn(granted: Bool) {
        track(.pushOptIn, ["granted": granted ? "true" : "false"])
    }

    func trackFriendAdd(method: String) {
        track(.friendAdd, ["method": method])
    }

    func trackPaywallView(feature: String?) {
        var props: [String: String] = [:]
        if let feature {
            props["feature"] = feature
        }
        track(.paywallView, props)
    }

    /// NS-60 — Home 「今日指引」 one-tap morning ritual.
    func trackMorningRitualTap(phase: String, hasIdentity: Bool) {
        track(.morningRitualTap, [
            "phase": phase,
            "has_identity": hasIdentity ? "true" : "false",
            "destination": "daily",
        ])
    }

    /// NS-61 — mute 24h from notification action (7d uses same event family via duration).
    func trackPushMute24h(source: String = "notification_action") {
        track(.pushMute24h, ["source": source, "duration": "24h"])
    }

    func trackPushMute(duration: String, source: String = "notification_action") {
        if duration == "24h" {
            trackPushMute24h(source: source)
        } else {
            track(.pushMute24h, ["source": source, "duration": duration])
        }
    }

    /// NS-61 — permanent opt-out with optional reason.
    func trackPushOptOut(reason: String?) {
        var props: [String: String] = ["granted": "false"]
        if let reason, !reason.isEmpty {
            props["reason"] = reason
        }
        track(.pushOptOut, props)
    }

    /// NS-115 — purpose-driven category toggle; correlate with `push_opt_out`.
    func trackPushCategoryToggled(category: NotificationCategory, enabled: Bool) {
        track(.pushCategoryToggled, [
            "category": category.analyticsKey,
            "state": enabled ? "on" : "off",
        ])
    }

    /// NS-62 — Home / Lock Screen widget tap deep-links into Daily.
    func trackWidgetTap(family: String? = nil, isStale: Bool = false) {
        var props: [String: String] = [
            "destination": "daily",
            "source": WidgetDeepLink.sourceQueryValue,
            "is_stale": isStale ? "true" : "false",
        ]
        if let family {
            props["family"] = family
        }
        track(.widgetTap, props)
    }

    /// NS-110 — today's widget face is fresh / read / paused (day-bound OK).
    func trackWidgetFreshnessOk(calendarDay: String, face: String) {
        track(.widgetFreshnessOk, [
            "calendar_day": calendarDay,
            "face": face,
            "surface": "widget",
        ])
    }

    /// NS-110 — widget waiting face (no fresh today teaser).
    func trackWidgetStaleWaiting(calendarDay: String) {
        track(.widgetStaleWaiting, [
            "calendar_day": calendarDay,
            "surface": "widget",
        ])
    }

    /// NS-110 — widget open failed to land on Daily.
    func trackWidgetDeeplinkMiss(reason: String) {
        track(.widgetDeeplinkMiss, [
            "reason": reason,
            "source": WidgetDeepLink.sourceQueryValue,
            "surface": "widget",
        ])
    }

    /// NS-125 — Profile glance-mode picker changed (`today_line` / `identity` / `read_prefer`).
    func trackWidgetGlanceModeSet(mode: String) {
        track(.widgetGlanceModeSet, [
            "mode": mode,
            "surface": "profile",
        ])
    }

    /// NS-125 — widget face rendered with mode dimension (no sentence / PII).
    func trackWidgetFaceRendered(mode: String, face: String, calendarDay: String) {
        track(.widgetFaceRendered, [
            "mode": mode,
            "face": face,
            "calendar_day": calendarDay,
            "surface": "widget",
        ])
    }

    /// NS-138 — widget 「今日已收」 App Intent succeeded (first mark for day-key).
    func trackWidgetMarkReceived(calendarDay: String) {
        track(.widgetMarkReceived, [
            "calendar_day": calendarDay,
            "surface": "widget",
        ])
    }

    /// NS-138 — widget receipt control tapped when already done for the day-key.
    func trackWidgetMarkReceivedAlreadyDone(calendarDay: String) {
        track(.widgetMarkReceivedAlreadyDone, [
            "calendar_day": calendarDay,
            "surface": "widget",
        ])
    }

    /// NS-138 — drain App Group pending widget-mark analytics queued by the extension.
    @discardableResult
    func flushWidgetMarkReceivedPending() -> Int {
        WidgetMarkReceived.flushPendingAnalytics { event, calendarDay in
            switch event {
            case WidgetMarkReceived.markReceivedEvent:
                trackWidgetMarkReceived(calendarDay: calendarDay)
            case WidgetMarkReceived.alreadyDoneEvent:
                trackWidgetMarkReceivedAlreadyDone(calendarDay: calendarDay)
            default:
                break
            }
        }
    }

    /// NS-64 — 「今日一識」 card surfaced / opened on Daily.
    func trackDailyLessonOpen(lessonId: String, kind: String, term: String) {
        track(.dailyLessonOpen, [
            "lesson_id": lessonId,
            "kind": kind,
            "term": term,
            "surface": "daily",
        ])
    }

    /// NS-64 — primary CTA 「讀完了」 (finite complete).
    func trackDailyLessonComplete(lessonId: String, kind: String, term: String) {
        track(.dailyLessonComplete, [
            "lesson_id": lessonId,
            "kind": kind,
            "term": term,
            "surface": "daily",
        ])
    }

    /// NS-65 — kind welcome-back sheet after quiet `daily_open` gap.
    func trackWelcomeBackShown(quietDays: Int) {
        track(.welcomeBackShown, [
            "quiet_days": String(quietDays),
            "threshold": String(WelcomeBackPolicy.defaultQuietDays),
        ])
    }

    /// NS-65 — primary CTA 「看看今天」 → Daily.
    func trackWelcomeBackContinue(quietDays: Int) {
        track(.welcomeBackContinue, [
            "quiet_days": String(quietDays),
            "destination": "daily",
        ])
    }

    /// NS-66 — evening wind-down reflection card shown (opt-in).
    func trackEveningWindDownShown(dayKey: String) {
        track(.eveningWindDownShown, [
            "day_key": dayKey,
            "surface": "daily",
        ])
    }

    /// NS-66 — private on-device journal note saved (no social share).
    func trackEveningJournalSaved(dayKey: String) {
        track(.eveningJournalSaved, [
            "day_key": dayKey,
            "surface": "daily",
            "shared": "false",
        ])
    }

    /// NS-67 — 「今日可聊」 conversation starters shown on 合盤 detail.
    func trackHepanPromptView(friendId: String, category: String, dayKey: String) {
        track(.hepanPromptView, [
            "friend_id": friendId,
            "category": category,
            "day_key": dayKey,
            "surface": "hepan",
        ])
    }

    /// NS-67 — optional share sheet including prompt text (no scores).
    func trackHepanPromptShare(friendId: String, category: String, dayKey: String) {
        track(.hepanPromptShare, [
            "friend_id": friendId,
            "category": category,
            "day_key": dayKey,
            "surface": "hepan",
        ])
    }

    /// NS-68 — Explore progressive path lesson opened.
    func trackExploreLessonOpen(moduleId: String) {
        track(.exploreLessonOpen, [
            "module_id": moduleId,
            "surface": "explore",
        ])
    }

    /// NS-68 — 「學完了」 finite complete (no autoplay next).
    func trackExploreLessonComplete(moduleId: String) {
        track(.exploreLessonComplete, [
            "module_id": moduleId,
            "surface": "explore",
        ])
    }

    /// NS-68 — optional 「在命盤上看看」 handoff.
    func trackExploreLessonToChart(moduleId: String) {
        track(.exploreLessonToChart, [
            "module_id": moduleId,
            "destination": "charts",
            "surface": "explore",
        ])
    }

    /// NS-69 — chart detail secondary CTA → Explore learn.
    func trackChartToExplore(glossaryKey: String, chartSystem: String) {
        track(.chartToExplore, [
            "glossary_key": glossaryKey,
            "chart_system": chartSystem,
            "surface": "chart",
            "destination": "explore",
        ])
    }

    /// NS-69 — Explore 「回到我的盤」.
    func trackExploreToChart(
        glossaryKey: String,
        chartSystem: String? = nil,
        highlightKind: String? = nil,
        highlightId: String? = nil
    ) {
        var props: [String: String] = [
            "glossary_key": glossaryKey,
            "surface": "explore",
            "destination": "charts",
        ]
        if let chartSystem { props["chart_system"] = chartSystem }
        if let highlightKind { props["highlight_kind"] = highlightKind }
        if let highlightId { props["highlight_id"] = highlightId }
        track(.exploreToChart, props)
    }

    /// NS-69 — dual explain toggle (once per key; not a push).
    func trackDualExplainToggle(glossaryKey: String, side: String) {
        track(.dualExplainToggle, [
            "glossary_key": glossaryKey,
            "side": side,
            "surface": "explore",
        ])
    }

    /// NS-70 — intentional Pause started (finite agency mute).
    func trackPauseStarted(days: Int?, until: Date) {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        var props: [String: String] = [
            "pause_until": formatter.string(from: until),
            "surface": "profile",
        ]
        if let days { props["days"] = String(days) }
        track(.pauseStarted, props)
    }

    /// NS-70 — Pause ended (auto expiry or after early resume).
    func trackPauseEnded(reason: String) {
        track(.pauseEnded, [
            "reason": reason,
            "surface": "profile",
        ])
    }

    /// NS-70 — one-tap 提早恢復.
    func trackPauseEarlyResume() {
        track(.pauseEarlyResume, [
            "surface": "profile",
        ])
    }

    /// NS-124 — post-Pause 「暫停結束」 sheet shown (one-shot per episode).
    func trackPauseResumeShown() {
        track(.pauseResumeShown, [
            "surface": "root",
        ])
    }

    /// NS-124 — primary CTA 「今日指引」 → Daily.
    func trackPauseResumeContinue() {
        track(.pauseResumeContinue, [
            "destination": "daily",
        ])
    }

    /// NS-124 — dismiss / 「稍後」 (still lands on Daily without nag).
    func trackPauseResumeDismiss() {
        track(.pauseResumeDismiss, [
            "surface": "root",
        ])
    }

    /// NS-71 — episodic long-gap re-entry sheet (≥14 quiet `daily_open` days).
    func trackLongGapReentryShown(silenceDays: Int) {
        track(.longGapReentryShown, [
            "silence_days": String(silenceDays),
            "threshold": String(ReentryPolicy.longGapDays),
        ])
    }

    /// NS-71 — primary CTA 「看看今天」 → Daily (today only).
    func trackLongGapReentryContinue(silenceDays: Int) {
        track(.longGapReentryContinue, [
            "silence_days": String(silenceDays),
            "destination": "daily",
        ])
    }

    /// NS-139 — mid-quiet 「今天就好」 sheet (default 7–13 quiet `daily_open` days).
    func trackMidQuietReentryShown(silenceDays: Int) {
        track(.midQuietReentryShown, [
            "silence_days": String(silenceDays),
            "band_min": String(ReentryPolicy.midQuietMinDays),
            "band_max": String(ReentryPolicy.midQuietMaxDays),
        ])
    }

    /// NS-139 — primary CTA 「今日指引」 → Daily (today only; no catch-up).
    func trackMidQuietReentryContinue(silenceDays: Int) {
        track(.midQuietReentryContinue, [
            "silence_days": String(silenceDays),
            "destination": "daily",
        ])
    }

    /// NS-139 — dismiss / 「稍後」 (still lands on Daily without nag).
    func trackMidQuietReentryDismiss() {
        track(.midQuietReentryDismiss, [
            "surface": "root",
        ])
    }

    /// NS-152 — quiet + new 節氣 eligibility (term id only; no birth PII).
    func trackJieQiReinviteEligible(termId: String, quietDays: Int) {
        track(.jieqiReinviteEligible, [
            "term_id": termId,
            "quiet_days": String(quietDays),
            "threshold": String(JieQiReinvitePolicy.quietDaysDefault),
        ])
    }

    /// NS-152 — in-app 「節氣新氣」 sheet shown.
    func trackJieQiReinviteShown(termId: String, quietDays: Int) {
        track(.jieqiReinviteShown, [
            "term_id": termId,
            "quiet_days": String(quietDays),
            "surface": "root",
        ])
    }

    /// NS-152 — Passive push scheduled for this 節氣 (opt-in only).
    func trackJieQiReinvitePushSent(termId: String) {
        track(.jieqiReinvitePushSent, [
            "term_id": termId,
            "slot": "jieqi_reinvite",
        ])
    }

    /// NS-152 — CTA / push open → Daily.
    func trackJieQiReinviteOpened(termId: String?, source: String) {
        var props: [String: String] = [
            "destination": "daily",
            "source": source,
        ]
        if let termId, !termId.isEmpty {
            props["term_id"] = termId
        }
        track(.jieqiReinviteOpened, props)
    }

    /// NS-152 — dismiss / 「稍後」 (still lands on Daily without nag).
    func trackJieQiReinviteDismissed(termId: String?) {
        var props: [String: String] = ["surface": "root"]
        if let termId, !termId.isEmpty {
            props["term_id"] = termId
        }
        track(.jieqiReinviteDismissed, props)
    }

    /// NS-153 — consecutive ignored reactivation touches (toward quiet).
    func trackReactivationIgnoreCount(streak: Int) {
        track(.reactivationIgnoreCount, [
            "streak": String(streak),
            "threshold": String(ReactivationQuietSettings.ignoreThreshold),
        ])
    }

    /// NS-153 — entered reactivation quiet after M ignores.
    func trackReactivationQuietEntered(streak: Int) {
        track(.reactivationQuietEntered, [
            "streak": String(streak),
            "threshold": String(ReactivationQuietSettings.ignoreThreshold),
        ])
    }

    /// NS-153 — exited quiet on meaningful return (no backlog blast).
    func trackReactivationQuietExited(reason: String) {
        track(.reactivationQuietExited, [
            "reason": reason,
        ])
    }

    /// NS-77 — cold/warm open daypart landed on 每日 (not via notification).
    func trackColdOpenLandedDaily(daypart: String, viaNotification: Bool = false) {
        track(.coldOpenLandedDaily, [
            "daypart": daypart,
            "via_notification": viaNotification ? "true" : "false",
            "destination": "daily",
        ])
    }

    /// NS-78 — morning 「今日已讀」 ritual complete (finite session closure).
    func trackMorningRitualComplete(durationSec: Int, usedExplicitDone: Bool) {
        track(.morningRitualComplete, [
            "duration_sec": String(max(0, durationSec)),
            "used_explicit_done": usedExplicitDone ? "true" : "false",
            "surface": "daily",
        ])
    }

    /// NS-86 — soft-ask presented after first 每日 / identity value.
    func trackSoftAskShown(autoShowCount: Int) {
        track(.softAskShown, [
            "auto_show_count": String(autoShowCount),
            "surface": "daily",
        ])
    }

    /// NS-86 — soft-ask Allow (before OS dialog).
    func trackSoftAskAccepted() {
        track(.softAskAccepted, ["surface": "daily"])
    }

    /// NS-86 — soft-ask Later (OS stays notDetermined).
    func trackSoftAskDeferred() {
        track(.softAskDeferred, ["surface": "daily"])
    }

    /// NS-86 — OS permission result after soft-ask Allow.
    func trackOSPermissionResult(granted: Bool) {
        if granted {
            track(.osPermissionGranted, ["surface": "soft_ask"])
            trackPushOptIn(granted: true)
        } else {
            track(.osPermissionDenied, ["surface": "soft_ask"])
        }
    }

    /// NS-86 — user-initiated Settings recovery while OS denied.
    func trackSettingsRecoveryOpened(source: String = "profile_toggle") {
        track(.settingsRecoveryOpened, [
            "source": source,
            "surface": "profile",
        ])
    }

    /// NS-129 — normalized auth status (`notDetermined|provisional|authorized|denied`).
    func trackPushAuthStatus(_ kind: NotificationPermissionGateway.AuthKind) {
        track(.pushAuthStatus, [
            "status": kind.analyticsValue,
            "surface": "push",
        ])
    }

    /// NS-129 — provisional quiet trial granted (Notification Center Direct-to-History).
    func trackPushProvisionalGranted() {
        track(.pushProvisionalGranted, ["surface": "daily"])
    }

    /// NS-129 — upgrade soft-ask shown while provisional.
    func trackPushUpgradeSoftAskShown(autoShowCount: Int) {
        track(.pushUpgradeSoftAskShown, [
            "auto_show_count": String(autoShowCount),
            "surface": "daily",
        ])
    }

    /// NS-129 — user tapped 「改為在鎖屏輕輕提醒」.
    func trackPushUpgradeSoftAskAccepted() {
        track(.pushUpgradeSoftAskAccepted, ["surface": "daily"])
    }

    /// NS-129 — user deferred provisional upgrade soft-ask.
    func trackPushUpgradeSoftAskDeclined() {
        track(.pushUpgradeSoftAskDeclined, ["surface": "daily"])
    }

    /// NS-156 — post-Allow expectation confirm shown (once per install).
    func trackPushPostAllowConfirmShown(eligibleDayKey: String) {
        track(.pushPostAllowConfirmShown, [
            "eligible_day_key": eligibleDayKey,
            "surface": "daily",
        ])
    }

    /// NS-156 — 「知道了」 dismiss.
    func trackPushPostAllowConfirmDismissed() {
        track(.pushPostAllowConfirmDismissed, ["surface": "daily"])
    }

    /// NS-156 — 「調整提醒」 → Profile 通知.
    func trackPushPostAllowConfirmOpenPrefs() {
        track(.pushPostAllowConfirmOpenPrefs, ["surface": "daily"])
    }

    /// NS-156 — 「先不要」 disables morning guidance category (OS permission stays).
    func trackPushPostAllowConfirmDisableGuidance() {
        track(.pushPostAllowConfirmDisableGuidance, ["surface": "daily"])
    }

    /// NS-157 — emit tone-lint fail / rewrite / fallback (+ optional alert).
    ///
    /// Correlate ``push_tone_lint_fallback`` rate with ``push_opt_out`` (NS-50).
    func trackPushToneLint(
        events: [String],
        dayKey: String,
        resolution: String,
        banClass: String? = nil
    ) {
        guard !events.isEmpty else { return }
        var props: [String: String] = [
            "day_key": dayKey,
            "resolution": resolution,
            "surface": "push",
        ]
        if let banClass, !banClass.isEmpty {
            props["ban_class"] = banClass
        }
        for name in events {
            guard let event = AnalyticsEvent(rawValue: name) else { continue }
            track(event, props)
        }
    }

    /// NS-87 — user chose morning ritual send time (hour bucket for dashboards).
    func trackPushSendTimeSet(hour: Int, minute: Int, clamped: Bool) {
        track(.pushSendTimeSet, [
            "hour_bucket": String(format: "%02d", max(0, min(23, hour))),
            "minute": String(format: "%02d", max(0, min(59, minute))),
            "clamped": clamped ? "true" : "false",
            "surface": "profile",
        ])
    }

    /// NS-87 — schedule refresh sanity (local notification / future APNs).
    /// NS-142 — always attaches ``push_interruption_level`` (Passive for guidance).
    func trackPushScheduledAt(
        hour: Int,
        minute: Int,
        dayKey: String,
        slot: String = "morning",
        interruptionLevel: String = PushInterruptionPolicy.defaultGuidance.rawValue
    ) {
        let level = PushInterruptionPolicy.assertGuidanceSafe(
            PushInterruptionPolicy.Level(rawValue: interruptionLevel)
                ?? PushInterruptionPolicy.defaultGuidance
        ).rawValue
        track(.pushScheduledAt, [
            "hour_bucket": String(format: "%02d", max(0, min(23, hour))),
            "minute": String(format: "%02d", max(0, min(59, minute))),
            "day_key": dayKey,
            "slot": slot,
            "timezone": TimeZone.current.identifier,
            "push_interruption_level": level,
        ])
        if PushInterruptionPolicy.bannedForGuidance.contains(
            PushInterruptionPolicy.Level(rawValue: interruptionLevel) ?? .passive
        ) {
            trackPushInterruptionLevelAlert(
                level: interruptionLevel,
                slot: slot,
                dayKey: dayKey
            )
        }
    }

    /// NS-100 — pending morning cancelled because Daily ritual already done.
    func trackPushMorningSuppressedAlreadyDone(dayKey: String) {
        track(.pushMorningSuppressedAlreadyDone, [
            "day_key": dayKey,
            "timezone": TimeZone.current.identifier,
        ])
    }

    /// NS-100 — morning banner suppressed while app is foreground.
    func trackPushMorningSuppressedForeground(dayKey: String) {
        track(.pushMorningSuppressedForeground, [
            "day_key": dayKey,
            "timezone": TimeZone.current.identifier,
        ])
    }

    /// NS-100 — morning Daily nudge actually delivered / presented.
    /// NS-142 — always attaches ``push_interruption_level``; alerts on ban.
    func trackPushMorningSent(
        dayKey: String,
        channel: String = "local",
        interruptionLevel: String = PushInterruptionPolicy.defaultGuidance.rawValue
    ) {
        let requested = PushInterruptionPolicy.Level(rawValue: interruptionLevel)
            ?? PushInterruptionPolicy.defaultGuidance
        let level = PushInterruptionPolicy.assertGuidanceSafe(requested).rawValue
        track(.pushMorningSent, [
            "day_key": dayKey,
            "channel": channel,
            "timezone": TimeZone.current.identifier,
            "push_interruption_level": level,
        ])
        if PushInterruptionPolicy.bannedForGuidance.contains(requested) {
            trackPushInterruptionLevelAlert(
                level: interruptionLevel,
                slot: "morning",
                dayKey: dayKey
            )
        }
        // NS-114 — remember delivery day for ignore-without-open evaluation.
        PushCooldownSettings.noteMorningDelivered()
    }

    /// NS-143 — user tapped 「稍後再看」 (notification action or in-app).
    func trackPushSnoozeTapped(dayKey: String, surface: String = "notification") {
        track(.pushSnoozeTapped, [
            "day_key": dayKey,
            "surface": surface,
            "slot": "morning",
        ])
    }

    /// NS-143 — snooze follow-up delivered (still Passive / NS-101).
    func trackPushSnoozeDelivered(
        dayKey: String,
        interruptionLevel: String = PushInterruptionPolicy.defaultGuidance.rawValue
    ) {
        let requested = PushInterruptionPolicy.Level(rawValue: interruptionLevel)
            ?? PushInterruptionPolicy.defaultGuidance
        let level = PushInterruptionPolicy.assertGuidanceSafe(requested).rawValue
        track(.pushSnoozeDelivered, [
            "day_key": dayKey,
            "slot": "morning",
            "push_interruption_level": level,
        ])
    }

    /// NS-142 — ops alert when guidance is tagged time-sensitive / critical.
    func trackPushInterruptionLevelAlert(level: String, slot: String, dayKey: String) {
        track(.pushInterruptionLevelAlert, [
            "push_interruption_level": level,
            "slot": slot,
            "day_key": dayKey,
            "action": "coerce_to_passive",
        ])
    }

    /// NS-114 — consecutive morning ignore streak (toward auto-cooldown).
    func trackPushIgnoreStreak(streak: Int) {
        track(.pushIgnoreStreak, [
            "streak": String(streak),
            "threshold": String(PushCooldownSettings.ignoreThreshold),
        ])
    }

    /// NS-114 — entered morning push cooldown after N ignores.
    func trackPushCooldownEntered(streak: Int) {
        track(.pushCooldownEntered, [
            "streak": String(streak),
            "threshold": String(PushCooldownSettings.ignoreThreshold),
        ])
    }

    /// NS-114 — exited cooldown on meaningful return (no backlog blast).
    func trackPushCooldownExited(reason: String) {
        track(.pushCooldownExited, [
            "reason": reason,
        ])
    }

    /// NS-128 — device IANA timezone updated (travel / first reliable read).
    ///
    /// Correlate with `push_opt_out` — bad TZ timing is the failure mode that
    /// drives permanent OS disable. Properties are IANA ids only (no PII).
    func trackPushTZUpdated(from previous: String?, to current: String) {
        var props: [String: String] = [
            "timezone_iana": current,
        ]
        if let previous, !previous.isEmpty {
            props["previous_iana"] = previous
        }
        track(.pushTZUpdated, props)
    }

    /// NS-128 — morning deferred for quiet hours or low-confidence TZ.
    func trackPushDeferredQuietHours(dayKey: String, reason: String) {
        track(.pushDeferredQuietHours, [
            "day_key": dayKey,
            "reason": reason,
        ])
    }

    /// NS-128 — ritual local day-key used for send idempotency / NS-100.
    func trackPushRitualDayKey(dayKey: String, timezoneIANA: String) {
        track(.pushRitualDayKey, [
            "day_key": dayKey,
            "timezone_iana": timezoneIANA,
        ])
    }

    /// NS-88 — user tapped a readable weather domain for the why-line.
    func trackDailyScoreTap(domainId: String, band: String, isFocus: Bool) {
        track(.dailyScoreTap, [
            "domain_id": domainId,
            "band": band,
            "is_focus": isFocus ? "true" : "false",
            "surface": "daily",
        ])
    }

    /// NS-88 — focus weather domain presented (once per strip appear).
    func trackDailyScoreFocusView(domainId: String) {
        track(.dailyScoreFocusView, [
            "domain_id": domainId,
            "surface": "daily",
        ])
    }

    /// NS-89 — user tapped a 「今日可選 / 今日緩一緩」 row for the why-line.
    func trackDailyAgencyTap(column: String, itemId: String) {
        track(.dailyAgencyTap, [
            "column": column,
            "item_id": itemId,
            "surface": "daily",
        ])
    }

    /// NS-144 — hard-day 「難日天氣」 composition painted (outside coreFunnel).
    func trackDailyHardDayShown(trigger: String, lowMeterCount: Int, hasPrimaryJi: Bool) {
        track(.dailyHardDayShown, [
            "trigger": trigger,
            "low_meter_count": String(lowMeterCount),
            "has_primary_ji": hasPrimaryJi ? "true" : "false",
            "surface": "daily",
        ])
    }

    /// NS-144 — user tapped the single hard-day 「可選」 gentle move.
    func trackDailyHardDayOptionalMoveTapped(trigger: String) {
        track(.dailyHardDayOptionalMoveTapped, [
            "trigger": trigger,
            "surface": "daily",
        ])
    }

    /// NS-145 — private 「這句留下」 set (length bucket only; never raw line).
    func trackDailyLineBookmarkSet(line: String, dayKey: String, surface: String = "daily") {
        track(
            .dailyLineBookmarkSet,
            DailyLineBookmark.analyticsProps(line: line, dayKey: dayKey, surface: surface)
        )
    }

    /// NS-145 — bookmark cleared.
    func trackDailyLineBookmarkCleared(dayKey: String, surface: String = "daily") {
        track(
            .dailyLineBookmarkCleared,
            DailyLineBookmark.analyticsProps(line: nil, dayKey: dayKey, surface: surface)
        )
    }

    /// NS-145 — kept line painted once on NS-98 calm glance.
    func trackDailyLineBookmarkReshown(line: String, dayKey: String, surface: String = "glance") {
        track(
            .dailyLineBookmarkReshown,
            DailyLineBookmark.analyticsProps(line: line, dayKey: dayKey, surface: surface)
        )
    }

    /// NS-158 — soft 「今日落實」 set (item id + day only; never raw phrase).
    func trackDailyCarrySet(itemId: String, dayKey: String, surface: String = "daily") {
        track(
            .dailyCarrySet,
            DailyCarry.analyticsProps(itemId: itemId, dayKey: dayKey, surface: surface)
        )
    }

    /// NS-158 — soft day-carry cleared (「先不帶」).
    func trackDailyCarryCleared(dayKey: String, surface: String = "daily") {
        track(
            .dailyCarryCleared,
            DailyCarry.analyticsProps(itemId: nil, dayKey: dayKey, surface: surface)
        )
    }

    /// NS-158 — carry crumb painted once on NS-98 / mid-day glance.
    func trackDailyCarryGlanceShown(itemId: String, dayKey: String, surface: String = "glance") {
        track(
            .dailyCarryGlanceShown,
            DailyCarry.analyticsProps(itemId: itemId, dayKey: dayKey, surface: surface)
        )
    }

    /// NS-90 — opaque invite minted / shared (token prefix only; never birth data).
    func trackHepanInviteSent(tokenPrefix: String) {
        track(.hepanInviteSent, [
            "token_prefix": tokenPrefix,
            "surface": "hepan",
        ])
    }

    /// NS-90 — invitee accepted before any score is shown.
    func trackHepanInviteAccepted() {
        track(.hepanInviteAccepted, ["surface": "hepan"])
    }

    /// NS-132 — invitee calm land opened (token prefix only).
    func trackHepanInviteeLandOpen(tokenPrefix: String) {
        track(.hepanInviteeLandOpen, [
            "token_prefix": tokenPrefix,
            "surface": "hepan",
        ])
    }

    /// NS-132 — personal 日主·命宮 wow painted before Accept.
    func trackHepanInviteeWowShown() {
        track(.hepanInviteeWowShown, ["surface": "hepan"])
    }

    /// NS-132 — informed accept (also pairs with `hepan_invite_accepted`).
    func trackHepanInviteeAccept() {
        track(.hepanInviteeAccept, ["surface": "hepan"])
    }

    /// NS-133 — 「何以如此」 sheet opened on 合盤 detail.
    func trackHepanWhyOpen(friendId: String, lens: String, dualShown: Bool) {
        track(.hepanWhyOpen, [
            "friend_id": friendId,
            "lens": lens,
            "dual_shown": dualShown ? "1" : "0",
            "surface": "hepan",
        ])
    }

    /// NS-133 — 「何以如此」 sheet dismissed (finite close).
    func trackHepanWhyComplete(friendId: String, lens: String) {
        track(.hepanWhyComplete, [
            "friend_id": friendId,
            "lens": lens,
            "surface": "hepan",
        ])
    }

    /// NS-133 — both 八字 + 紫微 bullets painted in the why sheet.
    func trackHepanWhyDualShown(friendId: String, lens: String) {
        track(.hepanWhyDualShown, [
            "friend_id": friendId,
            "lens": lens,
            "surface": "hepan",
        ])
    }

    /// NS-134 — 「想學再說」 expand (no XP / streaks).
    func trackExplainExpand(surface: String, glossaryKey: String, system: String?) {
        var props: [String: String] = [
            "surface": surface,
            "glossary_key": glossaryKey,
        ]
        if let system, !system.isEmpty {
            props["system"] = system
        }
        track(.explainExpand, props)
    }

    /// NS-134 — time spent on an explain card (seconds).
    func trackExplainTimeOnCard(surface: String, seconds: Int) {
        track(.explainTimeOnCard, [
            "surface": surface,
            "seconds": String(max(0, seconds)),
        ])
    }

    /// NS-134 — handoff / return toward Explore after deepen (24h window analytics).
    func trackExplainReturnExplore24h(surface: String, glossaryKey: String) {
        track(.explainReturnExplore24h, [
            "surface": surface,
            "glossary_key": glossaryKey,
            "window": "24h",
        ])
    }

    /// NS-135 — 「溫故」 chip painted (no push; distinct from daily_lesson / explore_curiosity).
    func trackWenguShown(termId: String, surface: String = "daily") {
        track(.wenguShown, [
            "term_id": termId,
            "surface": surface,
        ])
    }

    /// NS-135 — finite 溫故 sheet opened.
    func trackWenguOpen(termId: String, surface: String = "daily") {
        track(.wenguOpen, [
            "term_id": termId,
            "surface": surface,
        ])
    }

    /// NS-135 — 「先回到今日」 from 溫故 sheet.
    func trackWenguReturnDaily(termId: String, surface: String = "daily") {
        track(.wenguReturnDaily, [
            "term_id": termId,
            "surface": surface,
        ])
    }

    /// NS-132 — Not now / Close without deleting invitee chart.
    func trackHepanInviteeDefer() {
        track(.hepanInviteeDefer, ["surface": "hepan"])
    }

    /// NS-90 — quiet expiry signal (no guilt nudge copy in product).
    func trackHepanInviteExpired() {
        track(.hepanInviteExpired, ["surface": "hepan"])
    }

    /// NS-146 — 解除合盤 confirm sheet opened (no friend PII).
    func trackHepanRevokeOpened() {
        track(.hepanRevokeOpened, ["surface": "hepan"])
    }

    /// NS-146 — 解除合盤 confirmed; friendship + shared access cleared (no PII).
    func trackHepanRevokeConfirmed() {
        track(.hepanRevokeConfirmed, ["surface": "hepan"])
    }

    /// NS-147 — 「難處天氣」 friction composition painted (outside coreFunnel).
    func trackHepanFrictionShown(
        trigger: String,
        lowMeterCount: Int,
        hasPrimaryChongXing: Bool,
        lens: String
    ) {
        track(.hepanFrictionShown, [
            "trigger": trigger,
            "low_meter_count": String(lowMeterCount),
            "has_primary_chong_xing": hasPrimaryChongXing ? "true" : "false",
            "lens": lens,
            "surface": "hepan",
        ])
    }

    /// NS-147 — user tapped the single friction 「可選」 care move.
    func trackHepanFrictionOptionalMoveTapped(trigger: String, lens: String) {
        track(.hepanFrictionOptionalMoveTapped, [
            "trigger": trigger,
            "lens": lens,
            "surface": "hepan",
        ])
    }

    /// NS-91 — 合盤 detail shown with active relationship lens.
    func trackHepanLensView(lens: String, friendId: String) {
        track(.hepanLensView, [
            "lens": lens,
            "friend_id": friendId,
            "surface": "hepan",
        ])
    }

    /// NS-91 — user switched lens in-session (no reload).
    func trackHepanLensSwitch(lens: String, friendId: String) {
        track(.hepanLensSwitch, [
            "lens": lens,
            "friend_id": friendId,
            "surface": "hepan",
        ])
    }

    /// NS-92 — post-reveal climax surfaced (identity + Daily CTA).
    func trackOnboardingWowShown(identity: String) {
        // Do not send raw identity PII — only whether 命宮 stars were present.
        let hasMing = identity.contains("·") && !identity.contains("命宮")
        track(.onboardingWowShown, [
            "surface": "onboarding_climax",
            "has_ming_gong": hasMing ? "true" : "false",
        ])
    }

    /// NS-92 — primary CTA 「看今日指引」.
    func trackOnboardingToDailyTap() {
        track(.onboardingToDailyTap, [
            "destination": "daily",
            "source": OnboardingClimaxContent.dailySource,
        ])
    }

    /// NS-108 — user selected 「時辰不詳 / 不確定」 on the birth-time step.
    func trackOnboardingTimePrecisionUnknown() {
        track(.onboardingTimePrecisionUnknown, [
            "surface": "onboarding_birth_time",
            "precision": BirthTimePrecisionKind.unknown.rawValue,
        ])
    }

    /// NS-108 — unknown-time path completed into free 每日.
    func trackOnboardingUnknownToDaily() {
        track(.onboardingUnknownToDaily, [
            "destination": "daily",
            "source": OnboardingClimaxContent.dailySource,
            "precision": BirthTimePrecisionKind.unknown.rawValue,
        ])
    }

    /// NS-108 — soft 「稍後用定盤確認」 tapped (Profile / NS-23).
    func trackOnboardingDingpanInviteTap(source: String) {
        track(.onboardingDingpanInviteTap, [
            "surface": source,
            "destination": "profile",
        ])
    }

    /// NS-92 — secondary 「稍後再說」 (skips friends; no forced Daily).
    func trackOnboardingWowSkippedSecondary() {
        track(.onboardingWowSkippedSecondary, [
            "surface": "onboarding_climax",
            "action": "maybe_later",
        ])
    }

    /// NS-136 — 「兩種視角」 beat painted after reveal (before NS-92 climax).
    func trackOnboardingDualLensShown() {
        track(.onboardingDualLensShown, [
            "surface": "onboarding_dual_lens",
        ])
    }

    /// NS-136 — optional 「先看八字」 glance.
    func trackOnboardingDualLensPeekBazi() {
        track(.onboardingDualLensPeekBazi, [
            "surface": "onboarding_dual_lens",
            "peek": "bazi",
        ])
    }

    /// NS-136 — optional 「先看紫微」 glance.
    func trackOnboardingDualLensPeekZwds() {
        track(.onboardingDualLensPeekZwds, [
            "surface": "onboarding_dual_lens",
            "peek": "zwds",
        ])
    }

    /// NS-150 — 「排盤中」 wait painted (outside coreFunnel).
    func trackOnboardingChartBuildingShown() {
        track(.onboardingChartBuildingShown, [
            "surface": "onboarding_chart_building",
        ])
    }

    /// NS-150 — engines ready; `ready_ms` is wait duration only (no birth PII).
    func trackOnboardingChartBuildingReadyMs(_ readyMs: Int) {
        track(.onboardingChartBuildingReadyMs, [
            "surface": "onboarding_chart_building",
            "ready_ms": "\(max(0, readyMs))",
        ])
    }

    /// NS-150 — true failure during dual-engine wait (soft retry; no guilt).
    func trackOnboardingChartBuildingFailed() {
        track(.onboardingChartBuildingFailed, [
            "surface": "onboarding_chart_building",
        ])
    }

    /// NS-136 — primary continue → NS-92 Daily handoff route.
    func trackOnboardingDualLensContinued() {
        track(.onboardingDualLensContinued, [
            "surface": "onboarding_dual_lens",
            "destination": "onboarding_climax",
        ])
    }

    /// NS-93 — friends never forced; skip is first-class.
    func trackOnboardingFriendsSkipped(source: String) {
        track(.onboardingFriendsSkipped, [
            "surface": "onboarding",
            "source": source,
        ])
    }

    /// NS-93 — optional teaser 「邀請好友」 (no contacts auto-request).
    func trackOnboardingFriendsStarted(source: String) {
        track(.onboardingFriendsStarted, [
            "surface": "onboarding_friends_teaser",
            "source": source,
        ])
    }

    /// NS-93 — finish path never called `requestAuthorization` (QA: still notDetermined).
    func trackOnboardingOsPermissionBlocked() {
        track(.onboardingOsPermissionBlocked, [
            "surface": "onboarding",
            "expected_status": "notDetermined",
        ])
    }

    /// NS-94 — first Explore open on the anti-feed landing.
    func trackExploreFirstOpen(identity: String) {
        // Do not send raw 日主·命宮 PII — only whether 命宮 stars were present.
        let hasMing = identity.contains("·") && !identity.contains("命宮")
        track(.exploreFirstOpen, [
            "surface": "explore_landing",
            "has_ming_gong": hasMing ? "true" : "false",
            "lessons_completed": "0",
        ])
    }

    /// NS-94 — primary 「學這一小步」 into NS-68 suggested module.
    func trackExploreLandingCTA(moduleId: String?) {
        var props: [String: String] = [
            "surface": "explore_landing",
            "action": "start_step",
        ]
        if let moduleId { props["module_id"] = moduleId }
        track(.exploreLandingCta, props)
    }

    /// NS-94 — secondary 「稍後再說」 → calm stub (no streak guilt).
    func trackExploreLandingDismiss() {
        track(.exploreLandingDismiss, [
            "surface": "explore_landing",
            "action": "maybe_later",
        ])
    }

    /// NS-95 — Daily insight jargon chip tap.
    func trackDailyTermChipTap(glossaryKey: String, term: String) {
        track(.dailyTermChipTap, [
            "glossary_key": glossaryKey,
            "term": term,
            "surface": "daily",
        ])
    }

    /// NS-95 — 「這是什麼」 sheet dismissed (no auto-open next).
    func trackDailyTermSheetDismiss(glossaryKey: String, term: String) {
        track(.dailyTermSheetDismiss, [
            "glossary_key": glossaryKey,
            "term": term,
            "surface": "daily",
        ])
    }

    /// NS-95 — secondary 「學多一點」 into Explore (NS-68 / NS-47 via NS-69 keys).
    func trackDailyTermToExplore(glossaryKey: String, term: String, exploreModuleId: String?) {
        var props: [String: String] = [
            "glossary_key": glossaryKey,
            "term": term,
            "surface": "daily",
            "destination": "explore",
        ]
        if let exploreModuleId { props["module_id"] = exploreModuleId }
        track(.dailyTermToExplore, props)
    }

    /// NS-96 — soft widget-install education sheet presented after Daily value.
    func trackWidgetEduShown(trigger: String = "ritual_complete") {
        track(.widgetEduShown, [
            "surface": "daily",
            "trigger": trigger,
        ])
    }

    /// NS-96 — secondary 「稍後」 (still marks education completed; no guilt retry).
    func trackWidgetEduDismiss() {
        track(.widgetEduDismiss, [
            "surface": "daily",
            "action": "later",
        ])
    }

    /// NS-96 — primary 「我知道了」.
    func trackWidgetEduDone() {
        track(.widgetEduDone, [
            "surface": "daily",
            "action": "got_it",
        ])
    }

    /// NS-96 optional — WidgetKit reports an active 北辰 configuration.
    func trackWidgetInstalled(kind: String = DailyGuidanceWidgetKind.id) {
        track(.widgetInstalled, [
            "kind": kind,
            "surface": "widget",
        ])
    }

    /// NS-97 — evening soft-enable sheet presented after 「今日已讀」.
    func trackEveningSoftEnableShown(trigger: String = "ritual_complete") {
        track(.eveningSoftEnableShown, [
            "surface": "daily",
            "trigger": trigger,
        ])
    }

    /// NS-97 — accept → NS-66 evening toggle ON (no OS permission dialog).
    func trackEveningSoftEnableAccept(eveningHour: Int) {
        track(.eveningSoftEnableAccept, [
            "surface": "daily",
            "evening_hour": String(format: "%02d", eveningHour),
            "action": "accept",
        ])
    }

    /// NS-97 — decline / dismiss (Profile remains durable control).
    func trackEveningSoftEnableDecline() {
        track(.eveningSoftEnableDecline, [
            "surface": "daily",
            "action": "decline",
        ])
    }

    /// NS-97 — evening daypart cold/warm open landed on Daily (wind-down discoverable).
    func trackEveningColdOpen(daypart: String, viaNotification: Bool = false) {
        track(.eveningColdOpen, [
            "daypart": daypart,
            "via_notification": viaNotification ? "true" : "false",
            "surface": "cold_open",
        ])
    }

    /// NS-111 — evening wind-down finished (save note or 「收起今晚」).
    func trackEveningComplete(dayKey: String, via: String) {
        track(.eveningComplete, [
            "day_key": dayKey,
            "via": via,
            "surface": "daily",
        ])
    }

    /// NS-111 — evening local notification snoozed once.
    func trackEveningSnooze(dayKey: String) {
        track(.eveningSnooze, [
            "day_key": dayKey,
            "surface": "notification",
        ])
    }

    /// NS-111 — 「今晚略過」 from notification (quiet; no guilt).
    func trackEveningSkip(dayKey: String) {
        track(.eveningSkip, [
            "day_key": dayKey,
            "surface": "notification",
        ])
    }

    /// NS-111 — same-night 「今晚已收」 glance shown (`expanded` when re-opened card).
    func trackEveningReopenGlance(expanded: Bool = false) {
        track(.eveningReopenGlance, [
            "expanded": expanded ? "true" : "false",
            "surface": "daily",
        ])
    }

    /// NS-112 — 「今日可做」 micro-intent painted on unread Daily skim.
    func trackMorningMicroIntentShown(dayKey: String) {
        track(.morningMicroIntentShown, [
            "day_key": dayKey,
            "surface": "daily",
        ])
    }

    /// NS-112 — user tapped the single soft intent chip (acknowledgment only).
    func trackMorningMicroIntentChosen(dayKey: String) {
        track(.morningMicroIntentChosen, [
            "day_key": dayKey,
            "surface": "daily",
        ])
    }

    /// NS-112 — 「略過」 or 「今日已讀」 without selecting an intent.
    func trackMorningMicroIntentSkipped(dayKey: String, via: String) {
        track(.morningMicroIntentSkipped, [
            "day_key": dayKey,
            "via": via,
            "surface": "daily",
        ])
    }

    /// NS-113 — Daily rebound to a new local calendar day.
    ///
    /// - Parameter trigger: `foreground` | `calendar_day_changed` | `cold_open`.
    func trackDailyDayRollover(trigger: String, dayKey: String) {
        track(.dailyDayRollover, [
            "trigger": trigger,
            "day_key": dayKey,
            "surface": "daily",
        ])
    }

    /// NS-116 — paywall presenter blocked mid free morning ritual (happy path → 0).
    func trackDailyPaywallBlockedMidRitual(
        reason: String,
        phase: String,
        intent: String,
        surface: String = "daily"
    ) {
        track(.dailyPaywallBlockedMidRitual, [
            "reason": reason,
            "phase": phase,
            "intent": intent,
            "surface": surface,
        ])
    }

    /// NS-116 — optional soft upsell after 「今日已讀」.
    func trackDailySoftUpsellAfterComplete(dayKey: String) {
        track(.dailySoftUpsellAfterComplete, [
            "day_key": dayKey,
            "surface": "daily",
        ])
    }

    /// NS-116 — soft upsell dismissed (「維持免費」).
    func trackDailySoftUpsellDismiss(dayKey: String) {
        track(.dailySoftUpsellDismiss, [
            "day_key": dayKey,
            "surface": "daily",
            "action": "dismiss",
        ])
    }

    /// NS-130 — 「今天我關心」 picker painted (once per ritual day).
    func trackDailyFocusLensShown(domainId: String) {
        track(.dailyFocusLensShown, [
            "surface": "daily",
            DailyFocusLens.domainPropertyKey: domainId,
            "domain_id": domainId,
        ])
    }

    /// NS-130 — user changed the day-bound focus lens.
    func trackDailyFocusLensChanged(domainId: String) {
        track(.dailyFocusLensChanged, [
            "surface": "daily",
            DailyFocusLens.domainPropertyKey: domainId,
            "domain_id": domainId,
        ])
    }

    /// NS-131 — Stories composition rasterized / handed to the system share sheet.
    func trackDailyStoriesShareRender(hasIdentity: Bool, hasWeatherBand: Bool) {
        track(.dailyStoriesShareRender, [
            "surface": "daily",
            "template": "sentence_first",
            "has_identity": hasIdentity,
            "has_weather_band": hasWeatherBand,
        ])
    }

    /// NS-131 — rare opt-in for 「附上今日氣象」 on the Stories card.
    func trackDailyStoriesShareMeterOptIn() {
        track(.dailyStoriesShareMeterOptIn, [
            "surface": "daily",
            "template": "sentence_first",
        ])
    }

    /// NS-117 — soft 「兩種天氣」 dual-lens painted (payload `divergence: soft`).
    func trackDailyDivergenceShown() {
        track(.dailyDivergenceShown, [
            "surface": "daily",
            "state": "soft",
        ])
    }

    /// NS-117 — user focused the 八字 lens line.
    func trackDailyDivergenceBaziFocus() {
        track(.dailyDivergenceBaziFocus, [
            "surface": "daily",
            "system": "bazi",
        ])
    }

    /// NS-117 — user focused the 紫微 lens line.
    func trackDailyDivergenceZiweiFocus() {
        track(.dailyDivergenceZiweiFocus, [
            "surface": "daily",
            "system": "ziwei",
        ])
    }

    /// NS-117 — optional one-hop to 命盤 (or provenance).
    func trackDailyDivergenceChartHandoff(destination: String = "charts") {
        track(.dailyDivergenceChartHandoff, [
            "surface": "daily",
            "destination": destination,
        ])
    }

    /// NS-98 — same-day re-open glance presented or expanded (`expanded` bool).
    func trackSameDayReopenGlance(expanded: Bool) {
        track(.sameDayReopenGlance, [
            "expanded": expanded ? "true" : "false",
            "surface": "daily",
        ])
    }

    /// NS-99 — unread Daily first-viewport skim painted (identity + 「今日一句」).
    func trackDailyFirstViewportImpression(dualAware: Bool, isSkeleton: Bool) {
        track(.dailyFirstViewportImpression, [
            "dual_aware": dualAware ? "true" : "false",
            "is_skeleton": isSkeleton ? "true" : "false",
            "surface": "daily",
        ])
    }

    /// NS-99 — quiet 「八字 · 紫微」 peek opened (counts toward dual engagement).
    func trackDualPeekTap(source: String = "morning_lead") {
        track(.dualPeekTap, [
            "source": source,
            "surface": "daily",
        ])
    }

    /// NS-99 — time from Daily open until lead guidance is non-empty.
    func trackTimeToFirstGuidanceMs(_ ms: Int) {
        track(.timeToFirstGuidanceMs, [
            "ms": String(max(0, ms)),
            "surface": "daily",
        ])
    }

    /// NS-102 — user expands 「何以如此」 dual provenance (dual awareness without 命盤).
    func trackDailyProvenanceOpen(hasBazi: Bool, hasZiwei: Bool) {
        track(.dailyProvenanceOpen, [
            "has_bazi": hasBazi ? "true" : "false",
            "has_ziwei": hasZiwei ? "true" : "false",
            "surface": "daily",
        ])
    }

    /// NS-102 — 八字 grounding line painted inside provenance.
    func trackDailyProvenanceBaziView() {
        track(.dailyProvenanceBaziView, [
            "surface": "daily",
        ])
    }

    /// NS-102 — 紫微 grounding line painted inside provenance.
    func trackDailyProvenanceZiweiView() {
        track(.dailyProvenanceZiweiView, [
            "surface": "daily",
        ])
    }

    /// NS-103 — soft share affordance tapped (system share sheet).
    func trackDailySoftShareTap(hasIdentity: Bool) {
        track(.dailySoftShareTap, [
            "has_identity": hasIdentity ? "true" : "false",
            "surface": "daily",
            "channel": "system_share",
        ])
    }

    /// NS-103 — soft share copied to clipboard (same text contract as share).
    func trackDailySoftShareCopy(hasIdentity: Bool) {
        track(.dailySoftShareCopy, [
            "has_identity": hasIdentity ? "true" : "false",
            "surface": "daily",
            "channel": "clipboard",
        ])
    }

    /// NS-103 — system share sheet completed / dismissed after share.
    func trackDailySoftShareComplete(hasIdentity: Bool) {
        track(.dailySoftShareComplete, [
            "has_identity": hasIdentity ? "true" : "false",
            "surface": "daily",
            "channel": "system_share",
        ])
    }

    /// NS-109 — soft Sign in with Apple sheet after first Daily value.
    func trackAuthSoftAskShown(trigger: String = "ritual_complete") {
        track(.authSoftAskShown, [
            "surface": "daily",
            "trigger": trigger,
        ])
    }

    /// NS-109 — 「使用 Apple 登入」 → NS-04 coordinator.
    func trackAuthSoftAskAccepted() {
        track(.authSoftAskAccepted, [
            "surface": "daily",
            "action": "accept",
        ])
    }

    /// NS-109 — 「稍後」 sets `appleSoftAskDeferred` (no calendar nag).
    func trackAuthSoftAskDeferred() {
        track(.authSoftAskDeferred, [
            "surface": "daily",
            "action": "defer",
        ])
    }

    /// NS-140 — seed parked for tomorrow (length bucket only — never raw free-text).
    func trackMorningSeedSet(text: String, surface: String) {
        track(.morningSeedSet, MorningSeed.analyticsProps(text: text, surface: surface))
    }

    /// NS-140 — seed painted on unread Daily first-open.
    func trackMorningSeedShown(lengthBucket: String) {
        track(.morningSeedShown, [
            "surface": "daily",
            "length_bucket": lengthBucket,
        ])
    }

    /// NS-140 — user tapped to dismiss the morning seed line.
    func trackMorningSeedDismissed(lengthBucket: String) {
        track(.morningSeedDismissed, [
            "surface": "daily",
            "length_bucket": lengthBucket,
        ])
    }

    /// NS-140 — Settings cleared pending seed.
    func trackMorningSeedCleared(surface: String = "settings") {
        track(.morningSeedCleared, MorningSeed.analyticsProps(text: nil, surface: surface))
    }

    /// NS-141 — Stage A staged first-open painted.
    func trackMorningStagedOpen(dayKey: String) {
        track(.morningStagedOpen, [
            "surface": "daily",
            "day_key": dayKey,
        ])
    }

    /// NS-141 — Stage B via 「展開今日」 tap.
    func trackMorningStageBExpand(dayKey: String) {
        track(.morningStageBExpand, [
            "surface": "daily",
            "day_key": dayKey,
            "via": "tap",
        ])
    }

    /// NS-141 — Stage B via scroll past Stage A fold.
    func trackMorningStageBScroll(dayKey: String) {
        track(.morningStageBScroll, [
            "surface": "daily",
            "day_key": dayKey,
            "via": "scroll",
        ])
    }

    /// NS-154 — Stage A 「今天先到這」; includes `duration_sec` (same day-key as NS-78).
    func trackMorningEarlyClose(dayKey: String, durationSec: Int) {
        track(.morningEarlyClose, [
            "surface": "daily",
            "day_key": dayKey,
            "duration_sec": String(max(0, durationSec)),
            "via": "stage_a",
        ])
    }

    /// NS-154 — user expanded depth after early close (once per day).
    func trackMorningEarlyCloseThenExpand(dayKey: String, via: String) {
        track(.morningEarlyCloseThenExpand, [
            "surface": "daily",
            "day_key": dayKey,
            "via": via,
        ])
    }

    /// NS-155 — same-morning Stage B mid-ritual resume (no content payloads).
    func trackMorningMidResume(dayKey: String, hasScroll: Bool) {
        track(.morningMidResume, [
            "surface": "daily",
            "day_key": dayKey,
            "has_scroll": hasScroll ? "true" : "false",
        ])
    }

    /// NS-155 — 「接著剛才」 chip dismissed (`tap` or `auto_fade`).
    func trackMorningMidResumeDismiss(dayKey: String, via: String) {
        track(.morningMidResumeDismiss, [
            "surface": "daily",
            "day_key": dayKey,
            "via": via,
        ])
    }

    /// NS-126 — cue set (preset id or custom length/hash only — never raw free-text).
    func trackMorningCueSet(cue: String, surface: String) {
        track(.morningCueSet, MorningStackCue.analyticsProps(cue: cue, surface: surface))
    }

    /// NS-126 — cue cleared; Home line removed immediately.
    func trackMorningCueCleared(surface: String) {
        track(.morningCueCleared, MorningStackCue.analyticsProps(cue: nil, surface: surface))
    }

    /// NS-126 — Home ritual CTA tapped while cue is set.
    func trackMorningCueHomeTap(cue: String) {
        track(.morningCueHomeTap, MorningStackCue.analyticsProps(cue: cue, surface: "home"))
    }

    /// NS-127 — consecutive-day bridge painted (no streak length props).
    func trackMorningConsecutiveBridgeShown(dayKey: String) {
        track(
            .morningConsecutiveBridgeShown,
            MorningConsecutiveBridge.analyticsProps(dayKey: dayKey)
        )
    }

    /// NS-104 — 合盤 soft invite presented after first Daily value.
    func trackHepanSoftInviteShown(trigger: String = "ritual_complete") {
        track(.hepanSoftInviteShown, [
            "surface": "daily",
            "trigger": trigger,
        ])
    }

    /// NS-104 — 「邀請」 opens NS-90 invite composer (no Contacts permission).
    func trackHepanSoftInviteAccept() {
        track(.hepanSoftInviteAccept, [
            "surface": "daily",
            "action": "accept",
        ])
    }

    /// NS-104 — 「稍後」 / dismiss (quiet ≥7 days; max 2 automatic shows).
    func trackHepanSoftInviteDismiss() {
        track(.hepanSoftInviteDismiss, [
            "surface": "daily",
            "action": "dismiss",
        ])
    }

    /// NS-105 — dual 相處節奏 weather rows shown on accepted 合盤 detail.
    func trackHepanScoreView(lens: String, friendId: String) {
        track(.hepanScoreView, [
            "lens": lens,
            "friend_id": friendId,
            "surface": "hepan",
        ])
    }

    /// NS-105 — demoted numeric 「細節」 expanded (never the hero fate ring).
    func trackHepanScoreDetailExpand(lens: String, friendId: String) {
        track(.hepanScoreDetailExpand, [
            "lens": lens,
            "friend_id": friendId,
            "surface": "hepan",
        ])
    }

    /// NS-118 — day-bound 「今日相處」 glance painted on accepted friendship detail.
    func trackHepanTodayView(friendId: String, dayKey: String, lens: String) {
        track(.hepanTodayView, [
            "friend_id": friendId,
            "day_key": dayKey,
            "lens": lens,
            "surface": "hepan",
        ])
    }

    /// NS-118 — pair marked 「今日已收」 (finite close for the local day).
    func trackHepanTodayComplete(friendId: String, dayKey: String) {
        track(.hepanTodayComplete, [
            "friend_id": friendId,
            "day_key": dayKey,
            "surface": "hepan",
        ])
    }

    /// NS-118 — list 「今日可看」 highlight dismissed / snoozed until next day.
    func trackHepanTodayListHighlightDismiss(dayKey: String) {
        track(.hepanTodayListHighlightDismiss, [
            "day_key": dayKey,
            "surface": "hepan",
        ])
    }

    /// NS-119 — summary visibility chrome painted on friend detail.
    func trackHepanVisibilityDefaultView(friendId: String, scope: String) {
        track(.hepanVisibilityDefaultView, [
            "friend_id": friendId,
            "scope": scope,
            "surface": "hepan",
        ])
    }

    /// NS-119 — one-sided full-chart opt-in waiting on the other person.
    func trackHepanVisibilityOptInPending(friendId: String) {
        track(.hepanVisibilityOptInPending, [
            "friend_id": friendId,
            "surface": "hepan",
        ])
    }

    /// NS-119 — both opted into 「互相可見命盤」.
    func trackHepanVisibilityMutualEnabled(friendId: String) {
        track(.hepanVisibilityMutualEnabled, [
            "friend_id": friendId,
            "surface": "hepan",
        ])
    }

    /// NS-119 — full-chart opt-in revoked without deleting friendship.
    func trackHepanVisibilityRevoked(friendId: String) {
        track(.hepanVisibilityRevoked, [
            "friend_id": friendId,
            "surface": "hepan",
        ])
    }

    /// NS-120 — finite 「問問你的盤」 panel painted under lesson / chart / chip.
    func trackChartQAShown(entryKind: String, entryId: String, contextKey: String?) {
        var props: [String: String] = [
            "entry_kind": entryKind,
            "entry_id": entryId,
            "surface": "explore",
        ]
        if let contextKey { props["context_key"] = contextKey }
        track(.chartQAShown, props)
    }

    /// NS-120 — question submitted; only topic bucket (no raw question / PII).
    func trackChartQAAsk(entryKind: String, entryId: String, topic: String, turnIndex: Int) {
        track(.chartQAAsk, [
            "entry_kind": entryKind,
            "entry_id": entryId,
            "topic": topic,
            "turn_index": String(turnIndex),
            "surface": "explore",
        ])
    }

    /// NS-120 — answer rendered (online or offline canned).
    func trackChartQAAnswer(
        entryKind: String,
        entryId: String,
        topic: String,
        turnIndex: Int,
        offline: Bool,
        grounded: Bool
    ) {
        track(.chartQAAnswer, [
            "entry_kind": entryKind,
            "entry_id": entryId,
            "topic": topic,
            "turn_index": String(turnIndex),
            "offline": offline ? "true" : "false",
            "grounded": grounded ? "true" : "false",
            "surface": "explore",
        ])
    }

    /// NS-120 — session reached max turns / calm close.
    func trackChartQADone(entryKind: String, entryId: String, turns: Int) {
        track(.chartQADone, [
            "entry_kind": entryKind,
            "entry_id": entryId,
            "turns": String(turns),
            "surface": "explore",
        ])
    }

    /// NS-120 — daily free/premium quota exhausted soft notice.
    func trackChartQAQuota(entryKind: String, isPremium: Bool) {
        track(.chartQAQuota, [
            "entry_kind": entryKind,
            "is_premium": isPremium ? "true" : "false",
            "surface": "explore",
        ])
    }

    /// NS-106 — mid-lesson 「接著上次」 surface shown (no unfinished-queue count).
    func trackExploreResumeShown(moduleId: String?, stepIndex: Int?) {
        var props: [String: String] = ["surface": "explore"]
        if let moduleId { props["module_id"] = moduleId }
        if let stepIndex { props["step_index"] = String(stepIndex) }
        track(.exploreResumeShown, props)
    }

    /// NS-106 — primary 「接著上次」 into saved step.
    func trackExploreResumeTap(moduleId: String?) {
        var props: [String: String] = [
            "surface": "explore",
            "action": "resume",
        ]
        if let moduleId { props["module_id"] = moduleId }
        track(.exploreResumeTap, props)
    }

    /// NS-106 — secondary 「從頭再看」 resets step to 0 for that module.
    func trackExploreRestartTap(moduleId: String?) {
        var props: [String: String] = [
            "surface": "explore",
            "action": "restart",
        ]
        if let moduleId { props["module_id"] = moduleId }
        track(.exploreRestartTap, props)
    }

    /// NS-107 — in-lesson 「找找你的盤」 surface shown (no XP / streak props).
    func trackExploreLocateShown(moduleId: String?, system: String?, targetKey: String?) {
        var props: [String: String] = ["surface": "explore"]
        if let moduleId { props["module_id"] = moduleId }
        if let system { props["system"] = system }
        if let targetKey { props["target_key"] = targetKey }
        track(.exploreLocateShown, props)
    }

    /// NS-107 — correct tap or 「找到了」 (never a score).
    func trackExploreLocateSuccess(moduleId: String?, targetKey: String?) {
        var props: [String: String] = [
            "surface": "explore",
            "action": "success",
        ]
        if let moduleId { props["module_id"] = moduleId }
        if let targetKey { props["target_key"] = targetKey }
        track(.exploreLocateSuccess, props)
    }

    /// NS-107 — 「先略過」; still allows 「學完了」.
    func trackExploreLocateSkip(moduleId: String?, targetKey: String?) {
        var props: [String: String] = [
            "surface": "explore",
            "action": "skip",
        ]
        if let moduleId { props["module_id"] = moduleId }
        if let targetKey { props["target_key"] = targetKey }
        track(.exploreLocateSkip, props)
    }

    /// NS-107 — optional 「另一盤怎麼說」 finite peek (at most once / lesson).
    func trackExploreLocateDualPeek(moduleId: String?, dualKey: String?) {
        var props: [String: String] = [
            "surface": "explore",
            "action": "dual_peek",
        ]
        if let moduleId { props["module_id"] = moduleId }
        if let dualKey { props["dual_key"] = dualKey }
        track(.exploreLocateDualPeek, props)
    }

    /// NS-121 — post-lesson 「下一個好奇」 shown (adjacent or farewell).
    func trackExploreCuriosityShown(
        moduleId: String?,
        kind: String?,
        nextModuleId: String?,
        placementKey: String?
    ) {
        var props: [String: String] = ["surface": "explore"]
        if let moduleId { props["module_id"] = moduleId }
        if let kind { props["kind"] = kind }
        if let nextModuleId { props["next_module_id"] = nextModuleId }
        if let placementKey { props["placement_key"] = placementKey }
        track(.exploreCuriosityShown, props)
    }

    /// NS-121 — 「明天來看看」 bookmarks next lesson (does not auto-start).
    func trackExploreCuriosityBookmark(
        moduleId: String?,
        nextModuleId: String?,
        placementKey: String?
    ) {
        var props: [String: String] = [
            "surface": "explore",
            "action": "bookmark",
        ]
        if let moduleId { props["module_id"] = moduleId }
        if let nextModuleId { props["next_module_id"] = nextModuleId }
        if let placementKey { props["placement_key"] = placementKey }
        track(.exploreCuriosityBookmark, props)
    }

    /// NS-121 — dismiss / farewell close with no penalty.
    func trackExploreCuriosityDismiss(moduleId: String?, kind: String?) {
        var props: [String: String] = [
            "surface": "explore",
            "action": "dismiss",
        ]
        if let moduleId { props["module_id"] = moduleId }
        if let kind { props["kind"] = kind }
        track(.exploreCuriosityDismiss, props)
    }

    /// NS-148 — dual-theme bridge card opened (`theme_id` only; no PII).
    func trackExploreBridgeOpen(themeId: String) {
        track(.exploreBridgeOpen, [
            "surface": "explore",
            "theme_id": themeId,
        ])
    }

    /// NS-148 — both 八字 / 紫微 白話 panels painted (finite complete).
    func trackExploreBridgeComplete(themeId: String) {
        track(.exploreBridgeComplete, [
            "surface": "explore",
            "theme_id": themeId,
        ])
    }

    /// NS-148 — primary 「在你的盤上看看」 chart system handoff.
    func trackExploreBridgeChartToggle(themeId: String, chartSystem: String) {
        track(.exploreBridgeChartToggle, [
            "surface": "explore",
            "theme_id": themeId,
            "chart_system": chartSystem,
        ])
    }

    /// NS-148 — optional adjacent nudge after explicit close (never autoplay).
    func trackExploreBridgeNudgeShown(themeId: String, nextThemeId: String) {
        track(.exploreBridgeNudgeShown, [
            "surface": "explore",
            "theme_id": themeId,
            "next_theme_id": nextThemeId,
        ])
    }

    /// NS-148 — secondary soft return to Daily.
    func trackExploreBridgeDailyReturn(themeId: String) {
        track(.exploreBridgeDailyReturn, [
            "surface": "explore",
            "theme_id": themeId,
        ])
    }

    /// NS-149 — primary 「這一頁夠了」; time-to-close for close-rate analytics (no XP UI).
    func trackExplorePageClose(
        surface: String,
        entryContext: String,
        secondsOpen: Int,
        glossaryKey: String? = nil
    ) {
        var props: [String: String] = [
            "surface": surface,
            "entry_context": entryContext,
            "seconds_open": String(max(0, secondsOpen)),
        ]
        if let glossaryKey, !glossaryKey.isEmpty {
            props["glossary_key"] = glossaryKey
        }
        track(.explorePageClose, props)
    }

    /// NS-149 — optional adjacent curiosity accepted (never auto-opens next lesson).
    func trackExplorePageNudgeAccept(surface: String, nextId: String?) {
        var props: [String: String] = [
            "surface": surface,
        ]
        if let nextId, !nextId.isEmpty {
            props["next_id"] = nextId
        }
        track(.explorePageNudgeAccept, props)
    }

    /// NS-122 — draft written after advancing past Welcome (step bucket only; no birth PII).
    func trackOnboardingDraftSaved(step: Int) {
        track(.onboardingDraftSaved, [
            "surface": "onboarding",
            "step": "\(OnboardingDraft.clampedStep(step))",
        ])
    }

    /// NS-122 — cold-launch 「接著排盤」 resume surface painted.
    func trackOnboardingResumeShown(step: Int) {
        track(.onboardingResumeShown, [
            "surface": "onboarding_resume",
            "step": "\(OnboardingDraft.clampedStep(step))",
        ])
    }

    /// NS-122 — primary 「接著排盤」 continued.
    func trackOnboardingResumeContinued(step: Int) {
        track(.onboardingResumeContinued, [
            "surface": "onboarding_resume",
            "action": "continue",
            "step": "\(OnboardingDraft.clampedStep(step))",
        ])
    }

    /// NS-122 — quieter 「重新開始」 discarded draft (no shame).
    func trackOnboardingResumeRestarted() {
        track(.onboardingResumeRestarted, [
            "surface": "onboarding_resume",
            "action": "restart",
        ])
    }

    /// NS-123 — 「排盤用性別」 why-first step shown (step index only; no PII).
    func trackOnboardingGenderShown(step: Int) {
        track(.onboardingGenderShown, [
            "surface": "onboarding",
            "step": "\(step)",
        ])
    }

    /// NS-123 — engine gender chosen (`female` / `male`); step index for funnel order.
    func trackOnboardingGenderSelected(step: Int, value: String) {
        track(.onboardingGenderSelected, [
            "surface": "onboarding",
            "step": "\(step)",
            "value": value,
        ])
    }

    /// NS-137 — 「為何要出生地」 step shown (step index only; no lat/lon PII).
    func trackOnboardingCityShown(step: Int) {
        track(.onboardingCityShown, [
            "surface": "onboarding",
            "step": "\(step)",
        ])
    }

    /// NS-137 — curated city id + precision only (never raw coordinates).
    func trackOnboardingCitySelected(step: Int, cityId: String, precision: String) {
        track(.onboardingCitySelected, [
            "surface": "onboarding",
            "step": "\(step)",
            "city_id": cityId,
            "precision": precision,
        ])
    }

    /// NS-137 — skipped / unknown place honesty path.
    func trackOnboardingCitySkipped(step: Int) {
        track(.onboardingCitySkipped, [
            "surface": "onboarding",
            "step": "\(step)",
            "precision": BirthPlacePrecisionKind.unknown.rawValue,
        ])
    }

    /// NS-137 — optional GPS convenience tapped.
    func trackOnboardingCityGPSTapped(step: Int) {
        track(.onboardingCityGPSTapped, [
            "surface": "onboarding",
            "step": "\(step)",
        ])
    }

    /// NS-137 — OS Location denied; onboarding continues.
    func trackOnboardingCityGPSDenied(step: Int) {
        track(.onboardingCityGPSDenied, [
            "surface": "onboarding",
            "step": "\(step)",
        ])
    }

    /// NS-151 — 西曆 / 農曆 system selected (`solar` / `lunar`); no birth YMD PII.
    func trackOnboardingCalendarSystemSelected(step: Int, value: String) {
        track(.onboardingCalendarSystemSelected, [
            "surface": "onboarding",
            "step": "\(step)",
            "value": value,
        ])
    }

    /// NS-151 — 閏月 used; year + month only (no day / name).
    func trackOnboardingLeapMonthUsed(step: Int, year: Int, month: Int) {
        track(.onboardingLeapMonthUsed, [
            "surface": "onboarding",
            "step": "\(step)",
            "year": "\(year)",
            "month": "\(month)",
        ])
    }

    /// NS-151 — soft 立春 note expanded via 「了解更多」.
    func trackOnboardingLichunNoteExpanded(step: Int) {
        track(.onboardingLichunNoteExpanded, [
            "surface": "onboarding",
            "step": "\(step)",
        ])
    }
}

extension Bundle {
    /// Mixpanel project token — empty disables remote delivery.
    var mixpanelToken: String {
        let raw = (object(forInfoDictionaryKey: "MIXPANEL_TOKEN") as? String)?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        // Shared.xcconfig uses "unset" so the build setting is never empty.
        if raw.isEmpty || raw == "unset" || raw.hasPrefix("$(") {
            return ""
        }
        return raw
    }
}
