import SwiftUI

/// Spec §3.3 segmented control: [八字] | [紫微] (NS-27).
///
/// Drives `ChartSystemStore` with a smooth underline + content handoff animation.
struct ChartSystemSegmentedControl: View {
    @ObservedObject var store: ChartSystemStore

    var body: some View {
        HStack(spacing: 0) {
            ForEach(ChartSystem.allCases) { item in
                Button {
                    guard store.selected != item else { return }
                    withAnimation(ChartSystem.transitionAnimation) {
                        store.select(item)
                    }
                } label: {
                    Text(item.titleZh)
                        .font(NorthStarType.body(15, weight: .semibold))
                        .foregroundStyle(
                            store.isSelected(item)
                                ? Color.northStarParchment
                                : Color.northStarParchment.opacity(0.4)
                        )
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .overlay(alignment: .bottom) {
                            Rectangle()
                                .fill(store.isSelected(item) ? Color.northStarCinnabar : Color.clear)
                                .frame(height: 2)
                                .animation(ChartSystem.transitionAnimation, value: store.selected)
                        }
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("chartSystem.segment.\(item.rawValue)")
                .accessibilityLabel(item.titleZh)
                .accessibilityAddTraits(store.isSelected(item) ? [.isSelected] : [])
            }
        }
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(Color.northStarParchment.opacity(0.1))
                .frame(height: 1)
        }
        .accessibilityIdentifier("chartSystem.segmentedControl")
        .accessibilityElement(children: .contain)
    }
}
