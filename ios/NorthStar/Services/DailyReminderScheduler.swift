import Foundation
import UserNotifications

/// Morning (+ optional evening) reminders with quiet hours / mute (NS-34 / NS-61 / NS-87 / NS-128).
///
/// Morning fire time comes from ``PushCadenceSettings.morningReminderMinutes``
/// (default 08:00 local) — the single source of truth shared with APNs prefs.
///
/// **NS-128 day-key ADR:** schedule + suppress keys use
/// ``UserLocalTime.ritualLocalDate`` (IANA civil `YYYY-MM-DD`) — the same
/// contract as NS-113 Daily and NS-110 widget. Quiet hours evaluate in the
/// stored IANA zone at schedule time; a fire that would land inside quiet
/// hours after a TZ jump is **deferred** to the next allowed window (never
/// fire-through, never silent-drop without reschedule). Travel detection
/// cancels pending locals and reschedules **once** — no catch-up multi-push.
enum DailyReminderScheduler {
    static let defaultHour = PushCadenceSettings.defaultMorningHour
    static let defaultMinute = PushCadenceSettings.defaultMorningMinute
    static let notificationID = "northstar.daily.morning"
    static let eveningNotificationID = "northstar.daily.evening"
    /// NS-152 — Passive 「節氣新氣」 re-invite (≤1 per term; never stacks with morning).
    static let jieqiReinviteNotificationID = "northstar.daily.jieqi_reinvite"
    private static let enabledKey = "northstar.daily.remindersEnabled"

    static var isEnabled: Bool {
        get { UserDefaults.standard.bool(forKey: enabledKey) }
        set { UserDefaults.standard.set(newValue, forKey: enabledKey) }
    }

    /// Standard alert authorization (soft-ask Yes / Profile intentional toggle).
    ///
    /// Never call from onboarding (NS-93). Does **not** include `.provisional`.
    static func requestAuthorization() async -> Bool {
        do {
            return try await UNUserNotificationCenter.current()
                .requestAuthorization(options: [.alert, .sound, .badge])
        } catch {
            return false
        }
    }

    /// NS-129 — provisional quiet trial (Direct-to-History; no interruptive dialog).
    ///
    /// Request only after first Daily value while still `.notDetermined`.
    static func requestProvisionalAuthorization() async -> Bool {
        do {
            return try await UNUserNotificationCenter.current()
                .requestAuthorization(options: [.alert, .sound, .badge, .provisional])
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
            jieqiReinviteNotificationID,
        ])

        let morningOn = isEnabled
        // NS-129 — while provisional, morning 「今日一句」 only (no evening / promo).
        let authStatus = await UNUserNotificationCenter.current()
            .notificationSettings().authorizationStatus
        let provisionalTrial = NotificationPermissionGateway.isProvisionalQuietTrial(
            osStatus: authStatus
        )
        let eveningOn = provisionalTrial
            ? false
            : PushCadenceSettings.eveningWindDownEnabled
        guard morningOn || eveningOn else { return }

        // NS-61 short mute OR NS-70 intentional Pause — both suppress locals.
        if PushCadenceSettings.isMuted { return }
        if GuidancePauseSettings.isPaused { return }

        // NS-114 — before next window, count prior morning delivery-without-open as ignore.
        // NS-153 — count prior reactivation send with no open within 48h as ignore.
        await MainActor.run {
            if let result = PushCooldownSettings.evaluateDeliveryIgnoreBeforeNextWindow() {
                AnalyticsService.shared.trackPushIgnoreStreak(streak: result.streak)
                if result.enteredCooldown, !result.alreadyCounted {
                    AnalyticsService.shared.trackPushCooldownEntered(streak: result.streak)
                }
            }
            if let result = ReactivationQuietSettings.evaluateDeliveryIgnore() {
                if !result.alreadyCounted {
                    AnalyticsService.shared.trackReactivationIgnoreCount(streak: result.streak)
                }
                if result.enteredQuiet, !result.alreadyCounted {
                    AnalyticsService.shared.trackReactivationQuietEntered(streak: result.streak)
                    cancelPendingReactivationForQuiet()
                }
            }
        }

        // NS-152 — when quiet + new 節氣, prefer one Passive 「節氣新氣」 over morning nudge
        // (never stack both same day). NS-153 gates via reactivation_quiet inside policy.
        let jieqiPrefer = JieQiReinvitePolicy.shouldSchedulePush(morningNudgeSameDay: false)
        let skipReactivationQuiet = ReactivationQuietSettings.shouldSkipReactivationOutbound()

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

            // NS-114 — cooldown skips morning ritual only (evening + 節氣 independent).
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

            // NS-156 — after Allow, never schedule before firstGuidanceEligibleAt
            // (no same-morning catch-up when grant is past today's ritual clock).
            nextFire = PostAllowConfirm.clampFireDate(
                nextFire,
                hour: fireHour,
                minute: fireMinute
            )

            // Shared fire-time / quiet-hours defer for morning OR 節氣 slot.
            let wantsJieQi = jieqiPrefer.schedule && !skipReactivationQuiet && jieqiPrefer.term != nil
            let wantsMorning = !skipMorningForCooldown && !wantsJieQi
            if wantsJieQi || wantsMorning {
                // NS-128 — evaluate quiet hours in stored IANA; defer (never fire-through).
                var fireDate = nextFire
                let deferCheck = UserLocalTime.shouldDeferFire(date: fireDate)
                if deferCheck.defer {
                    let deferredDay = dayKey(fireDate)
                    await MainActor.run {
                        UserLocalTime.noteDeferredQuietHours(
                            dayKey: deferredDay,
                            reason: deferCheck.reason ?? "quiet_hours"
                        )
                    }
                    fireDate = UserLocalTime.nextQuietHoursOpen(after: fireDate)
                    // Re-anchor to ritual clock on the deferred local day.
                    let cal = UserLocalTime.calendar(
                        iana: UserLocalTime.storedIANA() ?? TimeZone.current.identifier
                    )
                    var comps = cal.dateComponents([.year, .month, .day], from: fireDate)
                    comps.hour = fireHour
                    comps.minute = fireMinute
                    comps.second = 0
                    if let anchored = cal.date(from: comps), anchored > .now {
                        fireDate = anchored
                    } else if let next = cal.date(byAdding: .day, value: 1, to: cal.date(from: comps) ?? fireDate) {
                        fireDate = next
                    }
                }
                // Still quiet after defer → do not enqueue; defer marker already logged.
                let stillQuiet = UserLocalTime.shouldDeferFire(date: fireDate).defer
                if !stillQuiet {
                    // NS-152 — never stack 節氣 invite with same-day morning Daily nudge.
                    // NS-153 — 節氣 may still fire while NS-114 morning cooldown is active.
                    if wantsJieQi, let term = jieqiPrefer.term {
                        await enqueueJieQiReinvite(
                            fireDate: fireDate,
                            fireHour: fireHour,
                            fireMinute: fireMinute,
                            term: term,
                            profile: profile,
                            center: center,
                            provisionalQuietTrial: provisionalTrial
                        )
                    } else if wantsMorning {
                        await enqueueMorning(
                            fireDate: fireDate,
                            fireHour: fireHour,
                            fireMinute: fireMinute,
                            profile: profile,
                            center: center,
                            provisionalQuietTrial: provisionalTrial
                        )
                    }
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

    /// NS-153 — cancel pending reactivation (節氣) sends only when entering quiet.
    static func cancelPendingReactivationForQuiet() {
        UNUserNotificationCenter.current()
            .removePendingNotificationRequests(withIdentifiers: [jieqiReinviteNotificationID])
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

    /// NS-143 — morning 「稍後再看」 once to next calm window (same ritual day).
    ///
    /// Replaces the pending morning id (still ≤2 attempts/day: original + snooze).
    /// No-ops when ritual already done (NS-100/78) or snooze already used.
    @discardableResult
    static func snoozeMorningOnce(
        profile: LocalUserProfile?,
        bodyFallback: String? = nil,
        now: Date = .now,
        defaults: UserDefaults = .standard,
        analyticsSurface: String = "notification"
    ) async -> Bool {
        // 「今日已讀」 → suppress / no-op (no “finish later” guilt).
        let ritualComplete = MorningRitualStore.isComplete(on: now, defaults: defaults)
        if ritualComplete {
            let key = MorningSnoozeStore.dayKey(for: now, defaults: defaults)
            MorningSnoozeStore.markSuppressed(dayKey: key, defaults: defaults)
            return false
        }

        guard let fire = MorningSnoozeStore.calmWindowFireDate(
            from: now,
            defaults: defaults,
            ritualDone: false
        ) else { return false }

        guard MorningSnoozeStore.markSnoozed(
            on: now,
            defaults: defaults,
            fireDate: fire
        ) else { return false }

        let day = MorningSnoozeStore.dayKey(for: now, defaults: defaults)
        await MainActor.run {
            AnalyticsService.shared.trackPushSnoozeTapped(
                dayKey: day,
                surface: analyticsSurface
            )
        }

        // Replace pending morning with the calm-window fire (same id → one nudge).
        UNUserNotificationCenter.current()
            .removePendingNotificationRequests(withIdentifiers: [notificationID])

        let iana = UserLocalTime.storedIANA(defaults: defaults) ?? TimeZone.current.identifier
        let cal = UserLocalTime.calendar(iana: iana)
        let fireHour = cal.component(.hour, from: fire)
        let fireMinute = cal.component(.minute, from: fire)

        if let profile {
            await enqueueMorning(
                fireDate: fire,
                fireHour: fireHour,
                fireMinute: fireMinute,
                profile: profile,
                center: UNUserNotificationCenter.current(),
                provisionalQuietTrial: false,
                isSnoozeFollowUp: true
            )
        } else {
            // Offline / no profile — keep NS-101-safe body from the original nudge.
            let trimmed = (bodyFallback ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            let body = trimmed.isEmpty
                ? "今天的指引還在——有空再打開即可。"
                : trimmed
            await enqueueMorningSnoozeFallback(
                fireDate: fire,
                fireHour: fireHour,
                fireMinute: fireMinute,
                body: body,
                calendar: cal
            )
        }
        return true
    }

    /// Fallback enqueue when profile is unavailable (still Passive + NS-101 markers).
    private static func enqueueMorningSnoozeFallback(
        fireDate: Date,
        fireHour: Int,
        fireMinute: Int,
        body: String,
        calendar: Calendar
    ) async {
        let content = UNMutableNotificationContent()
        content.title = "\(Brand.appName)"
        content.body = body
        content.sound = .default
        content.categoryIdentifier = PushCadenceSettings.categoryId
        content.userInfo = [
            "northstar_day": dayKey(fireDate),
            "slot": MorningPushSuppression.morningSlot,
            "type": "daily_morning",
            "payload_source": PushPayloadBuilder.payloadSource,
            MorningSnoozeStore.userInfoSnoozeKey: MorningSnoozeStore.userInfoSnoozeValue,
        ]
        let interruption = PushInterruptionPolicy.apply(
            to: content,
            category: PushCadenceSettings.categoryId,
            slot: "morning"
        )
        let comps = calendar.dateComponents(
            [.year, .month, .day, .hour, .minute],
            from: fireDate
        )
        let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
        let request = UNNotificationRequest(
            identifier: notificationID,
            content: content,
            trigger: trigger
        )
        try? await UNUserNotificationCenter.current().add(request)
        let key = dayKey(fireDate)
        await MainActor.run {
            AnalyticsService.shared.trackPushScheduledAt(
                hour: fireHour,
                minute: fireMinute,
                dayKey: key,
                slot: "morning",
                interruptionLevel: interruption.rawValue
            )
        }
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
        // NS-142 — Passive interruption; never Time Sensitive / Critical.
        let interruption = PushInterruptionPolicy.apply(
            to: content,
            category: PushCadenceSettings.eveningCategoryId,
            slot: "evening"
        )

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

        let key = dayKey(fireDate)
        let fireHour = calendar.component(.hour, from: fireDate)
        let fireMinute = calendar.component(.minute, from: fireDate)
        await MainActor.run {
            AnalyticsService.shared.trackPushScheduledAt(
                hour: fireHour,
                minute: fireMinute,
                dayKey: key,
                slot: "evening",
                interruptionLevel: interruption.rawValue
            )
        }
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
            let authStatus = await UNUserNotificationCenter.current()
                .notificationSettings().authorizationStatus
            let provisionalTrial = NotificationPermissionGateway.isProvisionalQuietTrial(
                osStatus: authStatus
            )
            // Morning path handled; still re-queue evening if that category is on
            // (NS-129 — never while provisional quiet trial).
            if !provisionalTrial,
               PushCadenceSettings.eveningWindDownEnabled,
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

        var fireDate = tomorrowFire
        let deferCheck = UserLocalTime.shouldDeferFire(date: fireDate)
        if deferCheck.defer {
            await MainActor.run {
                UserLocalTime.noteDeferredQuietHours(
                    dayKey: dayKey(fireDate),
                    reason: deferCheck.reason ?? "quiet_hours"
                )
            }
            return
        }

        let authStatus = await UNUserNotificationCenter.current()
            .notificationSettings().authorizationStatus
        let provisionalTrial = NotificationPermissionGateway.isProvisionalQuietTrial(
            osStatus: authStatus
        )
        await enqueueMorning(
            fireDate: fireDate,
            fireHour: fireHour,
            fireMinute: fireMinute,
            profile: profile,
            center: UNUserNotificationCenter.current(),
            provisionalQuietTrial: provisionalTrial
        )
    }

    /// Enqueue one morning local + emit schedule / ritual-day analytics (NS-128 / NS-129).
    /// NS-152 — Passive 「節氣新氣」 push (今日一句-class body + Daily deep-link).
    private static func enqueueJieQiReinvite(
        fireDate: Date,
        fireHour: Int,
        fireMinute: Int,
        term: JieQiCalendar.SolarTermBoundary,
        profile: LocalUserProfile,
        center: UNUserNotificationCenter,
        provisionalQuietTrial: Bool = false
    ) async {
        let guidance = DailyGuidanceLibrary.guidance(profile: profile)
        let lead = guidance.headline.trimmingCharacters(in: .whitespacesAndNewlines)
        let calm = JieQiReinviteCopy.calmLine(termNameZh: term.nameZh)
        let bodySource = lead.isEmpty ? calm : lead
        let payload = PushPayloadBuilder.buildMorning(
            jinYiJu: bodySource,
            dayMaster: nil,
            dayKey: dayKey(fireDate)
        )
        let content = UNMutableNotificationContent()
        content.title = "\(Brand.appName) · \(term.nameZh)"
        content.body = payload.body
        if provisionalQuietTrial {
            content.sound = nil
            content.badge = nil
        } else {
            content.sound = .default
        }
        content.categoryIdentifier = PushCadenceSettings.categoryId
        var info = payload.userInfo
        info["slot"] = "jieqi_reinvite"
        info["term_id"] = term.termId
        info["type"] = "jieqi_reinvite"
        content.userInfo = info
        let interruption = PushInterruptionPolicy.apply(
            to: content,
            category: PushCadenceSettings.categoryId,
            slot: "jieqi_reinvite"
        )

        let iana = UserLocalTime.storedIANA() ?? TimeZone.current.identifier
        let cal = UserLocalTime.calendar(iana: iana)
        let comps = cal.dateComponents(
            [.year, .month, .day, .hour, .minute],
            from: fireDate
        )
        let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
        let request = UNNotificationRequest(
            identifier: jieqiReinviteNotificationID,
            content: content,
            trigger: trigger
        )
        try? await center.add(request)

        let key = dayKey(fireDate)
        await MainActor.run {
            JieQiReinvitePolicy.markPushSent(termId: term.termId)
            // NS-153 — start 48h ignore window for this reactivation touch.
            ReactivationQuietSettings.noteSent(
                touchId: term.termId,
                type: .jieqiReinvite
            )
            AnalyticsService.shared.trackJieQiReinvitePushSent(termId: term.termId)
            AnalyticsService.shared.trackPushScheduledAt(
                hour: fireHour,
                minute: fireMinute,
                dayKey: key,
                slot: "jieqi_reinvite",
                interruptionLevel: interruption.rawValue
            )
            UserLocalTime.trackRitualDayKey(dayKey: key, iana: iana)
        }
    }

    private static func enqueueMorning(
        fireDate: Date,
        fireHour: Int,
        fireMinute: Int,
        profile: LocalUserProfile,
        center: UNUserNotificationCenter,
        provisionalQuietTrial: Bool = false,
        isSnoozeFollowUp: Bool = false
    ) async {
        // NS-101 — body = 「今日一句」 (same lead as NS-99); never upsell/FOMO teaser.
        let payload = DailyGuidanceLibrary.morningPushPayload(
            for: fireDate,
            profile: profile,
            record: true
        )
        let content = UNMutableNotificationContent()
        content.title = payload.title
        content.body = payload.body
        // NS-129 — provisional Direct-to-History: no sound / badge FOMO on app icon.
        if provisionalQuietTrial {
            content.sound = nil
            content.badge = nil
        } else {
            content.sound = .default
        }
        content.categoryIdentifier = PushCadenceSettings.categoryId
        var info = payload.userInfo
        // NS-143 — mark snooze follow-up for delivered analytics + Passive (NS-142).
        if isSnoozeFollowUp {
            info[MorningSnoozeStore.userInfoSnoozeKey] = MorningSnoozeStore.userInfoSnoozeValue
        }
        content.userInfo = info
        // NS-142 — Passive interruption; never Time Sensitive / Critical.
        let interruption = PushInterruptionPolicy.apply(
            to: content,
            category: PushCadenceSettings.categoryId,
            slot: "morning"
        )

        let iana = UserLocalTime.storedIANA() ?? TimeZone.current.identifier
        let cal = UserLocalTime.calendar(iana: iana)
        let comps = cal.dateComponents(
            [.year, .month, .day, .hour, .minute],
            from: fireDate
        )
        let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
        let request = UNNotificationRequest(
            identifier: notificationID,
            content: content,
            trigger: trigger
        )
        try? await center.add(request)

        let key = dayKey(fireDate)
        await MainActor.run {
            AnalyticsService.shared.trackPushToneLint(
                events: payload.toneAnalyticsEvents,
                dayKey: key,
                resolution: payload.toneResolution,
                banClass: payload.toneBanClass
            )
            AnalyticsService.shared.trackPushScheduledAt(
                hour: fireHour,
                minute: fireMinute,
                dayKey: key,
                slot: "morning",
                interruptionLevel: interruption.rawValue
            )
            UserLocalTime.trackRitualDayKey(dayKey: key, iana: iana)
        }
    }

    private static func nextMorning(hour: Int, minute: Int, from date: Date = .now) -> Date {
        let iana = UserLocalTime.storedIANA() ?? TimeZone.current.identifier
        let cal = UserLocalTime.calendar(iana: iana)
        var comps = cal.dateComponents([.year, .month, .day], from: date)
        comps.hour = hour
        comps.minute = minute
        comps.second = 0
        let todayFire = cal.date(from: comps) ?? date
        if todayFire > date { return todayFire }
        return cal.date(byAdding: .day, value: 1, to: todayFire) ?? todayFire.addingTimeInterval(86400)
    }

    /// NS-128 — ritual local day key (`YYYY-MM-DD` in stored IANA / device TZ).
    private static func dayKey(_ date: Date) -> String {
        let iana = UserLocalTime.storedIANA() ?? TimeZone.current.identifier
        let tz = TimeZone(identifier: iana) ?? .current
        return UserLocalTime.ritualLocalDate(for: date, timeZone: tz)
    }

    /// NS-128 — on IANA TZ change: cancel pending locals, reschedule once (no catch-up).
    static func handleTimezoneChangeIfNeeded(
        profile: LocalUserProfile,
        apiClient: APIClient? = nil,
        accessToken: String? = nil
    ) async {
        let sync = await MainActor.run {
            UserLocalTime.syncFromDevice()
        }
        guard sync.changed else {
            if sync.lowConfidenceDefer {
                // Conservative: cancel morning until a reliable IANA read arrives.
                UNUserNotificationCenter.current()
                    .removePendingNotificationRequests(withIdentifiers: [notificationID])
            }
            return
        }
        // Cancel all pending ritual locals, then schedule the next eligible morning once.
        UNUserNotificationCenter.current().removePendingNotificationRequests(
            withIdentifiers: [notificationID, eveningNotificationID]
        )
        // Sync IANA to server so remote dispatch uses send-time zone (not enrollment).
        if let apiClient {
            await PushNotificationService.syncTimezoneIANA(
                sync.currentIANA,
                apiClient: apiClient,
                accessToken: accessToken,
                dailyPushEnabled: isEnabled
            )
        }
        await scheduleMorningReminder(profile: profile)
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
