import Foundation

#if canImport(CoreLocation)
import CoreLocation
#endif

/// Birth-place precision for 真太陽時 (NS-137) — never invent silent certainty.
enum BirthPlacePrecisionKind: String, Codable, CaseIterable, Sendable {
    /// User picked a curated city (or GPS matched a preset tightly).
    case exact
    /// GPS / approximate fill — convenience only, not a surveyed birth site.
    case approx
    /// Skipped or unknown — honesty chrome; engine may use documented placeholders.
    case unknown
}

/// Policy + engine placeholders when place precision is unknown (NS-137 / NS-108 ethos).
enum BirthPlaceHonestyPolicy {
    /// Internal engine latitude when place is unknown — never present as a chosen city.
    static let enginePlaceholderLatitude = 0.0
    /// Internal engine longitude (120°E reference) — never present as a chosen city.
    static let enginePlaceholderLongitude = 120.0
    /// IANA fallback when place is unknown (civil clock only; not a birth site claim).
    static let enginePlaceholderTimezone = "Asia/Taipei"

    static func requiresHonesty(_ precision: BirthPlacePrecisionKind) -> Bool {
        precision == .unknown
    }

    static func kind(from raw: String?) -> BirthPlacePrecisionKind {
        guard let raw, let kind = BirthPlacePrecisionKind(rawValue: raw) else {
            return .unknown
        }
        return kind
    }

    /// Coordinates for chart / TST requests — placeholders only when unknown.
    static func engineCoordinates(
        precision: BirthPlacePrecisionKind,
        city: BirthCity
    ) -> (latitude: Double, longitude: Double, timezoneName: String) {
        switch precision {
        case .exact, .approx:
            return (city.latitude, city.longitude, city.timezoneName)
        case .unknown:
            return (
                enginePlaceholderLatitude,
                enginePlaceholderLongitude,
                enginePlaceholderTimezone
            )
        }
    }
}

/// Copy for reduced-precision place honesty (NS-137).
enum BirthPlaceHonestyCopy {
    static let noteZh = "出生地未填 · 真太陽時精度較粗，時辰交界僅供參考"
    static let noteEn = "Birth place unset · true solar time is approximate near 時辰 boundaries"
    static let skipCTAZh = "暫時略過"
    static let skipCTAEn = "Skip for now"

    static let bannedFragments: [String] = [
        "不填就排錯命運",
        "排錯命運",
        "不填會毀",
        "錯地毀一生",
        "大凶",
        "必須開啟定位",
        "拒絕定位無法排盤",
        "不給位置算不準一生",
    ]

    static func isCopySafe(_ text: String) -> Bool {
        !bannedFragments.contains { text.contains($0) }
    }
}

#if canImport(CoreLocation)
/// One-shot when-in-use location → nearest curated city (NS-137 optional GPS).
///
/// Denial never blocks onboarding; caller handles `.denied` / `.restricted`.
@MainActor
final class BirthPlaceGPSFiller: NSObject, CLLocationManagerDelegate {
    enum Outcome: Sendable {
        case city(BirthCity)
        case denied
        case failed
    }

    private let manager = CLLocationManager()
    private var continuation: CheckedContinuation<Outcome, Never>?

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyKilometer
    }

    /// Request a single location fix and map to the nearest searchable preset.
    func fillNearestCity() async -> Outcome {
        if continuation != nil {
            return .failed
        }
        let status = manager.authorizationStatus
        switch status {
        case .denied, .restricted:
            return .denied
        case .authorizedAlways, .authorizedWhenInUse:
            return await requestLocation()
        case .notDetermined:
            return await requestAuthThenLocation()
        @unknown default:
            return .failed
        }
    }

    private func requestAuthThenLocation() async -> Outcome {
        await withCheckedContinuation { (cont: CheckedContinuation<Outcome, Never>) in
            continuation = cont
            manager.requestWhenInUseAuthorization()
        }
    }

    private func requestLocation() async -> Outcome {
        await withCheckedContinuation { (cont: CheckedContinuation<Outcome, Never>) in
            continuation = cont
            manager.requestLocation()
        }
    }

    private func finish(_ outcome: Outcome) {
        continuation?.resume(returning: outcome)
        continuation = nil
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        Task { @MainActor in
            guard continuation != nil else { return }
            switch manager.authorizationStatus {
            case .denied, .restricted:
                finish(.denied)
            case .authorizedAlways, .authorizedWhenInUse:
                manager.requestLocation()
            case .notDetermined:
                break
            @unknown default:
                finish(.failed)
            }
        }
    }

    nonisolated func locationManager(
        _ manager: CLLocationManager,
        didUpdateLocations locations: [CLLocation]
    ) {
        Task { @MainActor in
            guard let loc = locations.last else {
                finish(.failed)
                return
            }
            let city = BirthCity.nearest(
                latitude: loc.coordinate.latitude,
                longitude: loc.coordinate.longitude
            )
            finish(.city(city))
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        Task { @MainActor in
            let ns = error as NSError
            if ns.domain == kCLErrorDomain, ns.code == CLError.denied.rawValue {
                finish(.denied)
            } else {
                finish(.failed)
            }
        }
    }
}
#endif
