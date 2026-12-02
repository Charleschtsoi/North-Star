import SwiftUI

/// NS-127 — one-breath consecutive-day bridge header (ink dissolve, no streak chrome).
///
/// Auto-clears after ~2s or when the parent flips `isPresented` off (first scroll).
/// Optional identity peek (NS-63) stays secondary to the bridge line.
struct MorningConsecutiveBridgeView: View {
    @Binding var isPresented: Bool
    let identityLine: String?
    let language: AppPreferencesStore.Language
    let reduceMotion: Bool

    @State private var visible = false
    @State private var clearTask: Task<Void, Never>?

    private var copy: MorningConsecutiveBridgeCopy.Resolved {
        MorningConsecutiveBridgeCopy.resolve(language: language)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(copy.line)
                .font(NorthStarType.display(17, weight: .medium))
                .foregroundStyle(Color.northStarParchment)
                .accessibilityAddTraits(.isHeader)

            if let identityLine, !identityLine.isEmpty {
                Text(identityLine)
                    .font(NorthStarType.caption(13))
                    .foregroundStyle(Color.northStarGold.opacity(0.85))
                    .accessibilityIdentifier("morningBridge.identity")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 20)
        .padding(.vertical, 14)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color.northStarParchment.opacity(0.08))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(Color.northStarGold.opacity(0.22), lineWidth: 1)
        )
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .opacity(visible ? 1 : 0)
        .offset(y: visible ? 0 : (reduceMotion ? 0 : -6))
        .accessibilityElement(children: .combine)
        .accessibilityLabel(copy.line)
        .accessibilityHint(copy.accessibilityHint)
        .accessibilityIdentifier("morningBridge.line")
        .onAppear {
            withAnimation(reduceMotion ? nil : .easeOut(duration: 0.45)) {
                visible = true
            }
            scheduleAutoClear()
        }
        .onDisappear {
            clearTask?.cancel()
            clearTask = nil
        }
        .onChange(of: isPresented) { _, presented in
            if !presented {
                dissolveAway()
            }
        }
    }

    private func scheduleAutoClear() {
        clearTask?.cancel()
        clearTask = Task { @MainActor in
            let ns = UInt64(MorningConsecutiveBridge.autoClearSeconds * 1_000_000_000)
            try? await Task.sleep(nanoseconds: ns)
            guard !Task.isCancelled, isPresented else { return }
            dissolveAway()
            isPresented = false
        }
    }

    private func dissolveAway() {
        withAnimation(reduceMotion ? nil : .easeIn(duration: 0.35)) {
            visible = false
        }
    }
}
