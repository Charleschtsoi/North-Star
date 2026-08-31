import SwiftUI

/// Spec §3.3 Tab 1 — 命盤 dual-system segmented control (NS-27).
///
/// Titles are Traditional Chinese (繁體中文): 八字 | 紫微.
enum ChartSystem: String, CaseIterable, Identifiable, Sendable {
    case bazi = "八字"
    case ziwei = "紫微"

    var id: String { rawValue }

    /// Segment label shown in the control.
    var titleZh: String { rawValue }

    /// Ordered titles for the segmented control: [八字] | [紫微].
    static var segmentedTitlesZh: [String] {
        allCases.map(\.rawValue)
    }

    /// Duration for the 八字 ↔ 紫微 content cross-fade / slide (smooth transition AC).
    static let transitionDuration: TimeInterval = 0.28

    /// Shared animation used when switching systems.
    static var transitionAnimation: Animation {
        .easeInOut(duration: transitionDuration)
    }

    /// Content transition applied to the active chart section.
    static var contentTransition: AnyTransition {
        .asymmetric(
            insertion: .opacity.combined(with: .move(edge: .trailing)).combined(with: .offset(y: 6)),
            removal: .opacity.combined(with: .move(edge: .leading)).combined(with: .offset(y: -4))
        )
    }
}
