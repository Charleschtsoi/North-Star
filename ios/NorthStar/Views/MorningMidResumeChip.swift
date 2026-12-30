import SwiftUI

/// NS-155 — soft 「接著剛才」 mid-ritual resume chip (auto-fade ≤4s or tap dismiss).
///
/// Pure chrome — no navigation stack hacks. Reduce Motion skips entrance/exit
/// animation but still restores position in the parent.
struct MorningMidResumeChip: View {
    @Binding var isPresented: Bool
    let language: AppPreferencesStore.Language
    let reduceMotion: Bool
    let onDismiss: (_ via: String) -> Void

    @State private var visible = false
    @State private var clearTask: Task<Void, Never>?

    private var label: String {
        MorningMidResume.Copy.chip(language: language)
    }

    private var hint: String {
        MorningMidResume.Copy.chipHint(language: language)
    }

    var body: some View {
        Button {
            dismiss(via: "tap")
        } label: {
            Text(label)
                .font(NorthStarType.caption(13, weight: .medium))
                .foregroundStyle(Color.northStarGold.opacity(0.92))
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(Color.northStarParchment.opacity(0.10))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .stroke(Color.northStarGold.opacity(0.28), lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
        .opacity(visible ? 1 : 0)
        .offset(y: visible ? 0 : (reduceMotion ? 0 : -4))
        .accessibilityLabel(MorningMidResume.Copy.chipEn)
        .accessibilityHint(hint)
        .accessibilityIdentifier("morningMidResume.chip")
        .onAppear {
            if reduceMotion {
                visible = true
            } else {
                withAnimation(.easeOut(duration: 0.35)) {
                    visible = true
                }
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
            let ns = UInt64(MorningMidResume.chipAutoFadeSeconds * 1_000_000_000)
            try? await Task.sleep(nanoseconds: ns)
            guard !Task.isCancelled, isPresented else { return }
            dismiss(via: "auto_fade")
        }
    }

    private func dismiss(via: String) {
        guard isPresented else { return }
        dissolveAway()
        isPresented = false
        onDismiss(via)
    }

    private func dissolveAway() {
        if reduceMotion {
            visible = false
        } else {
            withAnimation(.easeIn(duration: 0.28)) {
                visible = false
            }
        }
    }
}
