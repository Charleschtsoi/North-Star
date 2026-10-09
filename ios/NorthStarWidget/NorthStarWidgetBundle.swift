import SwiftUI
import WidgetKit

/// WidgetKit entry point for 北辰 glanceable daily guidance (NS-62).
@main
struct NorthStarWidgetBundle: WidgetBundle {
    var body: some Widget {
        DailyGuidanceWidget()
    }
}
