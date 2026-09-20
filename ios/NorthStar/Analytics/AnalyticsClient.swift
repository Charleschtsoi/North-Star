import Foundation

/// Transport for product analytics (NS-50).
///
/// Tech Spec §4.5: Mixpanel for behavior; Amplitude optional for retention.
/// MVP wires **Mixpanel** via HTTP Track API (no SPM) so Linux CI can smoke-test
/// contracts without CocoaPods. Swap `MixpanelHTTPClient` for the official SDK later.
protocol AnalyticsClient: AnyObject, Sendable {
    /// Provider id for diagnostics (`mixpanel`, `memory`, `console`, `noop`).
    var providerName: String { get }

    /// Whether this client will deliver events to a remote backend.
    var isRemoteWired: Bool { get }

    func track(event: AnalyticsEvent, properties: [String: String])
    func identify(userId: String, traits: [String: String])
    func reset()
}

/// In-memory sink used by unit tests and offline QA.
final class MemoryAnalyticsClient: AnalyticsClient, @unchecked Sendable {
    struct RecordedEvent: Equatable, Sendable {
        let name: String
        let properties: [String: String]
    }

    private let lock = NSLock()
    private(set) var events: [RecordedEvent] = []
    private(set) var identifiedUserId: String?
    private(set) var traits: [String: String] = [:]

    var providerName: String { "memory" }
    var isRemoteWired: Bool { false }

    func track(event: AnalyticsEvent, properties: [String: String]) {
        lock.lock()
        defer { lock.unlock() }
        events.append(RecordedEvent(name: event.rawValue, properties: properties))
    }

    func identify(userId: String, traits: [String: String]) {
        lock.lock()
        defer { lock.unlock() }
        identifiedUserId = userId
        self.traits = traits
    }

    func reset() {
        lock.lock()
        defer { lock.unlock() }
        events.removeAll()
        identifiedUserId = nil
        traits = [:]
    }

    func eventNames() -> [String] {
        lock.lock()
        defer { lock.unlock() }
        return events.map(\.name)
    }

    func count(of event: AnalyticsEvent) -> Int {
        lock.lock()
        defer { lock.unlock() }
        return events.filter { $0.name == event.rawValue }.count
    }
}

/// Debug logger — never leaves the device.
final class ConsoleAnalyticsClient: AnalyticsClient, @unchecked Sendable {
    var providerName: String { "console" }
    var isRemoteWired: Bool { false }

    func track(event: AnalyticsEvent, properties: [String: String]) {
        NSLog("[Analytics] %@ %@", event.rawValue, String(describing: properties))
    }

    func identify(userId: String, traits: [String: String]) {
        NSLog("[Analytics] identify %@ %@", userId, String(describing: traits))
    }

    func reset() {
        NSLog("[Analytics] reset")
    }
}

/// No-op sink when analytics is disabled.
final class NoOpAnalyticsClient: AnalyticsClient, @unchecked Sendable {
    var providerName: String { "noop" }
    var isRemoteWired: Bool { false }

    func track(event: AnalyticsEvent, properties: [String: String]) {}
    func identify(userId: String, traits: [String: String]) {}
    func reset() {}
}

/// Mixpanel HTTP Track / Engage client (NS-50).
///
/// Uses Mixpanel's public ingestion endpoints so we stay SDK-free on Linux CI.
/// Token comes from Info.plist `MIXPANEL_TOKEN` (empty → client still constructs
/// but `isRemoteWired` is false and track is a no-op).
final class MixpanelHTTPClient: AnalyticsClient, @unchecked Sendable {
    static let trackURL = URL(string: "https://api.mixpanel.com/track")!
    static let engageURL = URL(string: "https://api.mixpanel.com/engage")!

    let token: String
    private let session: URLSession
    private let lock = NSLock()
    private var distinctId: String

    var providerName: String { "mixpanel" }
    var isRemoteWired: Bool { !token.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    init(
        token: String,
        distinctId: String = UUID().uuidString,
        session: URLSession = .shared
    ) {
        self.token = token
        self.distinctId = distinctId
        self.session = session
    }

    func track(event: AnalyticsEvent, properties: [String: String]) {
        guard isRemoteWired else { return }
        var props: [String: Any] = [
            "token": token,
            "distinct_id": currentDistinctId(),
            "time": Int(Date().timeIntervalSince1970),
            "$insert_id": UUID().uuidString,
        ]
        for (key, value) in properties {
            props[key] = value
        }
        let payload: [[String: Any]] = [
            ["event": event.rawValue, "properties": props],
        ]
        postJSON(payload, to: Self.trackURL)
    }

    func identify(userId: String, traits: [String: String]) {
        lock.lock()
        distinctId = userId
        lock.unlock()
        guard isRemoteWired else { return }
        var set: [String: Any] = [:]
        for (key, value) in traits {
            set[key] = value
        }
        let payload: [[String: Any]] = [
            [
                "$token": token,
                "$distinct_id": userId,
                "$set": set,
            ],
        ]
        postJSON(payload, to: Self.engageURL)
    }

    func reset() {
        lock.lock()
        distinctId = UUID().uuidString
        lock.unlock()
    }

    private func currentDistinctId() -> String {
        lock.lock()
        defer { lock.unlock() }
        return distinctId
    }

    private func postJSON(_ payload: [[String: Any]], to url: URL) {
        guard
            let data = try? JSONSerialization.data(withJSONObject: payload),
            let encoded = data.base64EncodedString().addingPercentEncoding(
                withAllowedCharacters: .urlQueryAllowed
            )
        else { return }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue(
            "application/x-www-form-urlencoded",
            forHTTPHeaderField: "Content-Type"
        )
        request.httpBody = Data("data=\(encoded)".utf8)
        session.dataTask(with: request) { _, _, _ in
            // Fire-and-forget; growth tooling is best-effort.
        }.resume()
    }
}

/// Multiplexes to Mixpanel (when token present) + optional memory/console sinks.
final class CompositeAnalyticsClient: AnalyticsClient, @unchecked Sendable {
    private let clients: [AnalyticsClient]

    init(clients: [AnalyticsClient]) {
        self.clients = clients
    }

    var providerName: String {
        clients.map(\.providerName).joined(separator: "+")
    }

    var isRemoteWired: Bool {
        clients.contains(where: \.isRemoteWired)
    }

    func track(event: AnalyticsEvent, properties: [String: String]) {
        for client in clients {
            client.track(event: event, properties: properties)
        }
    }

    func identify(userId: String, traits: [String: String]) {
        for client in clients {
            client.identify(userId: userId, traits: traits)
        }
    }

    func reset() {
        for client in clients {
            client.reset()
        }
    }
}
