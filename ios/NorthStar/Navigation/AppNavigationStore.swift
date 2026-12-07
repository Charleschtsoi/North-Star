import Foundation
import Combine

/// Owns selected-tab state: AppStorage-compatible persistence + deep-link routing.
///
/// Inject `UserDefaults` in tests; production uses `.standard`.
@MainActor
final class AppNavigationStore: ObservableObject {
    @Published var selectedTab: AppTab {
        didSet {
            defaults.set(selectedTab.rawValue, forKey: AppTab.persistenceKey)
        }
    }

    /// Optional Daily section slug from `?section=` (NS-98 deep-link expand).
    ///
    /// When set, Daily skips the same-day 「已收到」 glance and shows full content
    /// so notification / section destinations still land correctly.
    @Published var pendingDailySection: String?

    /// Optional local calendar day from widget / push `?day=YYYY-MM-DD` (NS-110).
    ///
    /// Landing still selects Daily; consumers may align glance / analytics to this day.
    @Published var pendingDailyDay: String?

    /// NS-104 — soft invite accepted; Match tab should open the NS-90 invite composer.
    ///
    /// One-shot: MatchHomeView consumes this and mints a QR / share-link invite
    /// without requesting Contacts permission.
    @Published var pendingHepanInviteComposer: Bool = false

    /// NS-132 — opaque invite token from deep link / QR / paste → invitee land.
    ///
    /// Cleared on accept or defer; birth capture may dismiss the cover temporarily
    /// while the token remains so wow can resume. Persisted so a mid-onboarding
    /// deep link survives until MainTab appears.
    @Published var pendingHepanInviteToken: String? = nil

    /// Seconds to suppress NS-77 morning land after a deep-link / widget / notification open.
    static let externalDestinationSuppressionSeconds: TimeInterval = 3

    /// UserDefaults key for durable invitee-land token (NS-132).
    static let pendingHepanInviteTokenKey = "northstar.hepanInviteeLand.pendingToken"

    private let defaults: UserDefaults
    /// Wall-clock deadline while deep-link destinations win over daypart default (NS-77).
    private var suppressDaypartLandingUntil: Date?

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let raw = defaults.object(forKey: AppTab.persistenceKey) as? Int
        self.selectedTab = AppTab.restored(rawValue: raw)
        if let stored = defaults.string(forKey: Self.pendingHepanInviteTokenKey)?
            .trimmingCharacters(in: .whitespacesAndNewlines),
           !stored.isEmpty {
            self.pendingHepanInviteToken = stored
        }
    }

    /// Apply a deep-link URL; returns `true` when a tab was selected.
    ///
    /// Marks an external destination so NS-77 morning daypart land does not fight
    /// notification / widget / universal-link routing. When the URL targets Daily
    /// with a `section` query, stashes it for NS-98 forced expand. When `day=` is
    /// present (NS-110 widget), stashes the calendar day for Daily alignment.
    /// NS-132 — `northstar://hepan/invite/{token}` opens invitee land on 合盤.
    @discardableResult
    func open(url: URL) -> Bool {
        let raw = url.absoluteString
        if HepanInviteLink.isInviteDeepLink(raw) {
            openHepanInviteeLand(token: HepanInviteLink.token(from: raw))
            return true
        }
        guard let tab = AppTab.from(url: url) else { return false }
        selectedTab = tab
        if tab == .daily {
            if let section = Self.dailySection(from: url) {
                pendingDailySection = section
            }
            if let day = WidgetDeepLink.calendarDay(from: url) {
                pendingDailyDay = day
            }
        }
        noteExternalDestination()
        return true
    }

    /// Route invitee into NS-132 calm land (Match tab + pending token).
    func openHepanInviteeLand(token: String) {
        let trimmed = token.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        pendingHepanInviteToken = trimmed
        defaults.set(trimmed, forKey: Self.pendingHepanInviteTokenKey)
        selectedTab = .match
        noteExternalDestination()
    }

    /// Clear invitee-land token after accept / defer (keeps chart intact).
    func clearPendingHepanInviteToken() {
        pendingHepanInviteToken = nil
        defaults.removeObject(forKey: Self.pendingHepanInviteTokenKey)
    }

    /// Parse `section` query from a Daily deep-link URL (e.g. `?section=lesson`).
    static func dailySection(from url: URL) -> String? {
        guard AppTab.from(url: url) == .daily else { return nil }
        guard let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems else {
            return nil
        }
        let raw = items.first(where: { $0.name == "section" })?.value?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard let raw, !raw.isEmpty else { return nil }
        return raw
    }

    /// Consume a pending Daily section deep-link (one-shot).
    @discardableResult
    func consumePendingDailySection() -> String? {
        let value = pendingDailySection
        pendingDailySection = nil
        return value
    }

    /// Consume a pending Daily calendar-day deep-link (one-shot, NS-110).
    @discardableResult
    func consumePendingDailyDay() -> String? {
        let value = pendingDailyDay
        pendingDailyDay = nil
        return value
    }

    /// Request Match tab + NS-90 invite composer (NS-104 soft-invite accept).
    func openHepanInviteComposer() {
        pendingHepanInviteComposer = true
        selectedTab = .match
        noteExternalDestination()
    }

    /// Consume pending invite-composer request (one-shot).
    @discardableResult
    func consumePendingHepanInviteComposer() -> Bool {
        let value = pendingHepanInviteComposer
        pendingHepanInviteComposer = false
        return value
    }

    /// Whether an invitee land cover should present for the pending token.
    var hasPendingHepanInviteeLand: Bool {
        guard let token = pendingHepanInviteToken else { return false }
        return !token.isEmpty
    }

    /// Record that this activation arrived via deep link / notification / widget.
    func noteExternalDestination(
        now: Date = Date(),
        suppressFor: TimeInterval = AppNavigationStore.externalDestinationSuppressionSeconds
    ) {
        suppressDaypartLandingUntil = now.addingTimeInterval(suppressFor)
    }

    /// Whether daypart landing should yield to an external destination right now.
    func hasActiveExternalDestination(now: Date = Date()) -> Bool {
        guard let until = suppressDaypartLandingUntil else { return false }
        return now < until
    }

    /// Consume the external-destination suppression flag for one cold-open evaluation.
    ///
    /// Returns `true` when a recent deep-link should win (and clears the window).
    @discardableResult
    func consumeExternalDestinationSuppression(now: Date = Date()) -> Bool {
        guard hasActiveExternalDestination(now: now) else {
            suppressDaypartLandingUntil = nil
            return false
        }
        suppressDaypartLandingUntil = nil
        return true
    }

    /// Re-read persisted selection (e.g. after process restore checks in tests).
    func reloadFromPersistence() {
        let raw = defaults.object(forKey: AppTab.persistenceKey) as? Int
        selectedTab = AppTab.restored(rawValue: raw)
    }
}
