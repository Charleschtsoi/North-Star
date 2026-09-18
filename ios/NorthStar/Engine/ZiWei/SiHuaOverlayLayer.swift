import SwiftUI

/// Color-coded 四化 overlay layers on the 紫微 chart (NS-30 / Product Spec §3.3).
///
/// 本命(紅) / 大限(綠) / 流年(藍) / 流月(橘) — natal 生年四化 stays free;
/// transit layers align with premium `sihua_overlays` monetization.
enum SiHuaOverlayLayer: String, CaseIterable, Identifiable, Codable, Sendable {
    case natal
    case daxian
    case liunian
    case liuyue

    var id: String { rawValue }

    /// Traditional Chinese toggle label.
    var titleZh: String {
        switch self {
        case .natal: return "本命"
        case .daxian: return "大限"
        case .liunian: return "流年"
        case .liuyue: return "流月"
        }
    }

    /// Spec color cue (紅 / 綠 / 藍 / 橘).
    var colorHintZh: String {
        switch self {
        case .natal: return "紅"
        case .daxian: return "綠"
        case .liunian: return "藍"
        case .liuyue: return "橘"
        }
    }

    /// Ink-wash accent for badges and toggle chips.
    var accentColor: Color {
        switch self {
        case .natal:
            return Color.northStarCinnabar
        case .daxian:
            return Color(red: 62 / 255, green: 148 / 255, blue: 101 / 255) // 綠
        case .liunian:
            return Color(red: 64 / 255, green: 120 / 255, blue: 184 / 255) // 藍
        case .liuyue:
            return Color(red: 220 / 255, green: 120 / 255, blue: 48 / 255) // 橘
        }
    }

    /// Free tier keeps 本命 only; transit overlays require premium.
    var requiresPremium: Bool {
        self != .natal
    }

    var accessibilityIdentifier: String {
        "ziwei.sihuaToggle.\(rawValue)"
    }
}

/// One 祿/權/科/忌 mark attributed to a specific overlay layer.
struct SiHuaOverlayMark: Equatable, Sendable, Identifiable {
    let layer: SiHuaOverlayLayer
    let kindZh: String
    let starNameZh: String

    var id: String { "\(layer.rawValue)-\(starNameZh)-\(kindZh)" }

    /// Compact glyph shown beside a star (祿/權/科/忌 → last char).
    var compactGlyph: String {
        guard let last = kindZh.last else { return kindZh }
        return String(last)
    }
}

/// Toggle selection state — multiple layers may be on at once (combine AC).
struct SiHuaOverlaySelection: Equatable, Sendable {
    var enabled: Set<SiHuaOverlayLayer>

    static let freeDefault = SiHuaOverlaySelection(enabled: [.natal])
    static let allOn = SiHuaOverlaySelection(enabled: Set(SiHuaOverlayLayer.allCases))

    func isOn(_ layer: SiHuaOverlayLayer) -> Bool {
        enabled.contains(layer)
    }

    /// Toggle a layer when the entitlement allows it.
    mutating func toggle(_ layer: SiHuaOverlayLayer, isPremium: Bool) -> SiHuaOverlayToggleResult {
        if layer.requiresPremium && !isPremium {
            return .paywall
        }
        if enabled.contains(layer) {
            // Keep at least 本命 visible so the chart never loses natal 四化 context.
            if layer == .natal && enabled.count == 1 {
                return .unchanged
            }
            enabled.remove(layer)
        } else {
            enabled.insert(layer)
        }
        return .changed
    }
}

enum SiHuaOverlayToggleResult: Equatable, Sendable {
    case changed
    case paywall
    case unchanged
}
