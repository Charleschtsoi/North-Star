import Foundation
import UserNotifications

/// Morning (+ optional evening) reminders with quiet hours / mute (NS-34 / NS-61 / NS-87).
///
/// Morning fire time comes from ``PushCadenceSettings.morningReminderMinutes``
/// (default 08:00 local) — the single source of truth shared with APNs prefs.
enum DailyReminderScheduler {
    static let defaultHour = PushCadenceSettings.defaultMorningHour
    static let defaultMinute = PushCadenceSettings.defaultMorningMinute
    static let notificationID = "northstar.daily.morning"
    static let eveningNotificationID = "northstar.daily.evening"
    private static let enabledKey = "northstar.daily.remindersEnabled"

    static var isEnabled: Bool {
        get { UserDefaults.standard.bool(forKey: enabledKey) }
        set { UserDefaults.standard.set(newValue, forKey: enabledKey) }
    }

    static func requestAuthorization() async -> Bool {
        do {
            return try await UNUserNotificationCenter.current()
                .requestAuthorization(options: [.alert, .sound, .badge])
        } catch {
            return false
        }
    }

    /// Schedule morning and/or evening locals per NS-115 category prefs.
    ///
    /// Categories are independent: morning OFF still allows evening ON (and
    /// vice versa). Quiet hours (NS-61), ritual clock (NS-87), Pause (NS-70),
    /// already-done (NS-100), and cooldown (NS-114) still apply per category.
    ///
    /// When `hour` / `minute` are omitted, uses the user-chosen ritual clock
    /// from ``PushCadenceSettings`` (NS-87). Changing that preference and
    /// calling this again reschedules within the same session.
    static func scheduleMorningReminder(
        profile: LocalUserProfile,
        hour: Int? = nil,
        minute: Int? = nil
    ) async {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [
            notificationID,
            eveningNotificationID,
        ])

        let morningOn = isEnabled
        let eveningOn = PushCadenceSettings.eveningWindDownEnabled
        guard morningOn || eveningOn else { return }

        // NS-61 short mute OR NS-70 intentional Pause — both suppress locals.
        if PushCadenceSettings.isMuted { return }
        if GuidancePauseSettings.isPaused { return }

        // NS-114 — before next window, count prior delivery-without-open as ignore.
        await MainActor.run {
            if let result = PushCooldownSettings.evaluateDeliveryIgnoreBeforeNextWindow() {
                AnalyticsService.shared.trackPushIgnoreStreak(streak: result.streak)
                if result.enteredCooldown, !result.alreadyCounted {
                    AnalyticsService.shared.trackPushCooldownEntered(streak: result.streak)
                }
            }
        }

        await MainActor.run {
            PushNotificationService.registerEthicalCategories()
            PushNotificationService.registerForRemoteNotifications()
        }

        if morningOn {
            let sendHour = hour ?? PushCadenceSettings.morningSendHour
            let sendMinute = minute ?? PushCadenceSettings.morningSendMinute
            // Defensive clamp — prefs setter already clamps; keep schedule safe.
            let clamped = PushCadenceSettings.clampMorningMinutes(sendHour * 60 + sendMinute)
            let fireHour = clamped.minutes / 60
            let fireMinute = clamped.minutes % 60

            // NS-114 — cooldown skips morning only (evening independent).
            let skipMorningForCooldown = PushCooldownSettings.shouldSkipMorningSend()

            // NS-100 — if ritual already done today, never re-queue today's morning;
            // jump to tomorrow's morning while still allowing evening for today.
            var nextFire = nextMorning(hour: fireHour, minute: fireMinute)
            if MorningPushSuppression.isRitualDone(), dayKey(nextFire) == dayKey(.now) {
                // Skip today's morning silently here; `cancelTodaysMorningIfRitualDone`
                // owns the suppressed_already_done analytics when a pending existed.
                if let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: nextFire) {
                    nextFire = tomorrow
                }
            }
            if !skipMorningForCooldown, !PushCadenceSettings.inQuietHours(date: nextFire) {
                // NS-101 — body = 「今日一句」 (same lead as NS-99); never upsell/FOMO teaser.
                let payload = DailyGuidanceLibrary.morningPushPayload(
                    for: nextFire,
                    profile: profile,
                    record: true
                )
                let content = UNMutableNotificationContent()
                content.title = payload.title
                content.body = payload.body
                content.sound = .default
                content.categoryIdentifier = PushCadenceSettings.categoryId
                content.userInfo = payload.userInfo

                let comps = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: nextFire)
                let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
                let request = UNNotificationRequest(identifier: notificationID, content: content, trigger: trigger)
                try? await center.add(request)

                await MainActor.run {
                    AnalyticsService.shared.trackPushScheduledAt(
                        hour: fireHour,
                        minute: fireMinute,
                        dayKey: dayKey(nextFire),
                        slot: "morning"
                    )
                }
            }
        }

        // Evening is independent of morning category / suppress (NS-100) / cooldown (NS-114).
        if eveningOn {
            let eveningAnchor = Calendar.current.startOfDay(for: .now)
            await scheduleEveningWindDown(profile: profile, relativeTo: eveningAnchor)
        }
    }

    /// NS-114 — cancel pending morning requests when entering cooldown (keep evening).
    static func cancelPendingMorningForCooldown() {
        UNUserNotificationCenter.current()
            .removePendingNotificationRequests(withIdentifiers: [notificationID])
    }

    private static func scheduleEveningWindDown(profile: LocalUserProfile, relativeTo morning: Date) async {
        // NS-66 — only when opted in and inside the user-chosen evening window.
        guard PushCadenceSettings.eveningWindDownEnabled else { return }
        let cal = Calendar.current
        var comps = cal.dateComponents([.year, .month, .day], from: morning)
        comps.hour = PushCadenceSettings.eveningHour
        comps.minute = 0
        comps.second = 0
        guard let evening = cal.date(from: comps) else { return }
        // Re-check with the concrete fire date (quiet hours / mute / hour window).
        guard EveningWindDownLibrary.mayScheduleLocalNotification(date: evening, calendar: cal)
        else { return }

        let guidance = DailyGuidanceLibrary.guidance(profile: profile)
        let reflection = EveningWindDownLibrary.resolve(guidance: guidance, date: evening, calendar: cal)
        await enqueueEveningNotification(
            fireDate: evening,
            reflection: reflection,
            calendar: cal
        )
    }

    /// NS-111 — cancel tonight’s pending evening nudge after 「今晚已收」 / skip.
    static func cancelEveningWindDownTonight() async {
        UNUserNotificationCenter.current()
            .removePendingNotificationRequests(withIdentifiers: [eveningNotificationID])
    }

    /// NS-111 — 「今晚略過」 from notification action (quiet; no guilt).
    static func skipEveningWindDownTonight(
        now: Date = .now,
        calendar: Calendar = .current,
        defaults: UserDefaults = .standard
    ) async {
        _ = EveningCompleteStore.markSkipped(on: now, calendar: calendar, defaults: defaults)
        AnalyticsService.shared.trackEveningSkip(
            dayKey: EveningCompleteStore.dayKey(for: now, calendar: calendar)
        )
        await cancelEveningWindDownTonight()
    }

    /// NS-111 — snooze once (+30–60 min), still one evening slot toward NS-61 daily cap.
    @discardableResult
    static func snoozeEveningWindDownOnce(
        profile: LocalUserProfile?,
        bodyFallback: String? = nil,
        now: Date = .now,
        calendar: Calendar = .current,
        defaults: UserDefaults = .standard
    ) async -> Bool {
        guard let fire = EveningCompleteStore.snoozeFireDate(
            from: now,
            calendar: calendar,
            defaults: defaults
        ) else { return false }
        guard EveningCompleteStore.markSnoozed(
            on: now,
            calendar: calendar,
            defaults: defaults
        ) else { return false }

        let day = EveningCompleteStore.dayKey(for: now, calendar: calendar)
        AnalyticsService.shared.trackEveningSnooze(dayKey: day)

        // Replace pending evening with the snoozed fire (same id → still one nudge).
        await cancelEveningWindDownTonight()

        let body: String
        if let profile {
            let guidance = DailyGuidanceLibrary.guidance(profile: profile)
            let reflection = EveningWindDownLibrary.resolve(
                guidance: guidance,
                date: fire,
                calendar: calendar
            )
            body = reflection.questionZh
        } else {
            let trimmed = (bodyFallback ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            body = trimmed.isEmpty
                ? "晚間收心還在——有空再打開即可。"
                : trimmed
        }
        await enqueueEveningNotification(
            fireDate: fire,
            body: body,
            calendar: calendar
        )
        return true
    }

    private static func enqueueEveningNotification(
        fireDate: Date,
        reflection: EveningWindDownContent,
        calendar: Calendar
    ) async {
        await enqueueEveningNotification(
            fireDate: fireDate,
            body: reflection.questionZh,
            calendar: calendar
        )
    }

    private static func enqueueEveningNotification(
        fireDate: Date,
        body: String,
        calendar: Calendar
    ) async {
        let content = UNMutableNotificationContent()
        content.title = "\(Brand.appName) · 晚間收心"
        content.body = body
        content.sound = .default
        // NS-111 — dedicated evening category (open / snooze / skip).
        content.categoryIdentifier = PushCadenceSettings.eveningCategoryId
        content.userInfo = [
            "northstar_day": dayKey(fireDate),
            "slot": "evening",
            "surface": "evening_wind_down",
        ]

        let triggerComps = calendar.dateComponents(
            [.year, .month, .day, .hour, .minute],
            from: fireDate
        )
        let trigger = UNCalendarNotificationTrigger(dateMatching: triggerComps, repeats: false)
        let request = UNNotificationRequest(
            identifier: eveningNotificationID,
            content: content,
            trigger: trigger
        )
        try? await UNUserNotificationCenter.current().add(request)
    }

    /// Call on app foreground so the pending body tracks 流日.
    ///
    /// Also re-applies the current timezone + ritual clock (NS-87) without
    /// requiring an app reinstall. NS-115: refresh when either category is on.
    static func refreshIfNeeded(profile: LocalUserProfile) async {
        guard isEnabled || PushCadenceSettings.eveningWindDownEnabled else { return }
        // NS-100 — if ritual already done today, cancel today's morning only
        // before a full refresh would re-schedule it.
        let cancelled = await cancelTodaysMorningIfRitualDone(profile: profile)
        if cancelled {
            // Morning path handled; still re-queue evening if that category is on.
            if PushCadenceSettings.eveningWindDownEnabled,
               !PushCadenceSettings.isMuted,
               !GuidancePauseSettings.isPaused {
                let eveningAnchor = Calendar.current.startOfDay(for: .now)
                await scheduleEveningWindDown(profile: profile, relativeTo: eveningAnchor)
            }
            return
        }
        await scheduleMorningReminder(profile: profile)
    }

    /// NS-100 — when ritual-done before today's pending morning fire, cancel
    /// **only** that day's morning request (leave evening + future days).
    ///
    /// Returns `true` when today's morning pending was cancelled (and tomorrow
    /// morning was re-queued when reminders remain enabled).
    @discardableResult
    static func cancelTodaysMorningIfRitualDone(
        profile: LocalUserProfile,
        now: Date = .now,
        defaults: UserDefaults = .standard,
        calendar: Calendar = .current
    ) async -> Bool {
        guard MorningPushSuppression.isRitualDone(
            on: now,
            defaults: defaults,
            calendar: calendar
        ) else { return false }

        let today = dayKey(now)
        let center = UNUserNotificationCenter.current()
        let pending = await center.pendingNotificationRequests()
        guard let morning = pending.first(where: { $0.identifier == notificationID }) else {
            return false
        }
        let pendingDay = (morning.content.userInfo["northstar_day"] as? String) ?? ""
        guard pendingDay == today else {
            // Pending is already for a future day — leave it alone.
            return false
        }

        // Cancel morning only — do **not** remove eveningNotificationID.
        center.removePendingNotificationRequests(withIdentifiers: [notificationID])

        await MainActor.run {
            AnalyticsService.shared.trackPushMorningSuppressedAlreadyDone(dayKey: today)
        }

        // Re-queue tomorrow's morning without touching evening.
        guard isEnabled,
              !PushCadenceSettings.isMuted,
              !GuidancePauseSettings.isPaused,
              !PushCooldownSettings.shouldSkipMorningSend()
        else {
            return true
        }
        await scheduleTomorrowMorningOnly(profile: profile, relativeTo: now)
        return true
    }

    /// Schedule the next calendar day's morning nudge (NS-100 reschedule path).
    private static func scheduleTomorrowMorningOnly(
        profile: LocalUserProfile,
        relativeTo now: Date
    ) async {
        let sendHour = PushCadenceSettings.morningSendHour
        let sendMinute = PushCadenceSettings.morningSendMinute
        let clamped = PushCadenceSettings.clampMorningMinutes(sendHour * 60 + sendMinute)
        let fireHour = clamped.minutes / 60
        let fireMinute = clamped.minutes % 60

        let cal = Calendar.current
        var comps = cal.dateComponents([.year, .month, .day], from: now)
        comps.hour = fireHour
        comps.minute = fireMinute
        comps.second = 0
        guard let todayFire = cal.date(from: comps),
              let tomorrowFire = cal.date(byAdding: .day, value: 1, to: todayFire)
        else { return }

        if PushCadenceSettings.inQuietHours(date: tomorrowFire) { return }

        let payload = DailyGuidanceLibrary.morningPushPayload(
            for: tomorrowFire,
            profile: profile,
            record: true
        )
        let content = UNMutableNotificationContent()
        content.title = payload.title
        content.body = payload.body
        content.sound = .default
        content.categoryIdentifier = PushCadenceSettings.categoryId
        content.userInfo = payload.userInfo

        let triggerComps = cal.dateComponents(
            [.year, .month, .day, .hour, .minute],
            from: tomorrowFire
        )
        let trigger = UNCalendarNotificationTrigger(dateMatching: triggerComps, repeats: false)
        let request = UNNotificationRequest(
            identifier: notificationID,
            content: content,
            trigger: trigger
        )
        try? await UNUserNotificationCenter.current().add(request)

        await MainActor.run {
            AnalyticsService.shared.trackPushScheduledAt(
                hour: fireHour,
                minute: fireMinute,
                dayKey: dayKey(tomorrowFire),
                slot: "morning"
            )
        }
    }

    private static func nextMorning(hour: Int, minute: Int, from date: Date = .now) -> Date {
        let cal = Calendar.current
        var comps = cal.dateComponents([.year, .month, .day], from: date)
        comps.hour = hour
        comps.minute = minute
        comps.second = 0
        let todayFire = cal.date(from: comps) ?? date
        if todayFire > date { return todayFire }
        return cal.date(byAdding: .day, value: 1, to: todayFire) ?? todayFire.addingTimeInterval(86400)
    }

    private static func dayKey(_ date: Date) -> String {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone.current
        f.dateFormat = "yyyy-MM-dd"
        return f.string(from: date)
    }

    /// Disable morning category only (NS-115) — keeps evening pending / prefs.
    static func disableMorningCategory() {
        isEnabled = false
        NotificationCategory.morningDaily.cancelPendingLocals()
    }

    /// Legacy alias — morning category OFF without touching evening (NS-115).
    ///
    /// Prefer ``disableMorningCategory()`` at new call sites. Does **not**
    /// revoke OS notification permission or clear evening wind-down.
    static func disable() {
        disableMorningCategory()
    }

    /// Disable evening category only — keeps morning pending / prefs.
    static func disableEveningCategory() {
        PushCadenceSettings.eveningWindDownEnabled = false
        NotificationCategory.eveningWindDown.cancelPendingLocals()
    }
}
