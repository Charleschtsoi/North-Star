import SwiftUI

/// Reusable 日主·命宮 personal welcome for Home, Daily, and Profile (NS-63).
///
/// Format example: 「早安，壬水 · 紫微天府」. Motion is a one-shot ink-fade
/// (opacity + slight rise) — never a looping / spammy animation.
struct IdentityGreetingView: View {
    let model: IdentityGreetingModel
    var language: AppPreferencesStore.Language = .zhHant
    /// When false, parent owns the fade (e.g. shared scroll appear).
    var animateOnAppear: Bool = true

    @State private var inkVisible = false

    private var line: String { model.displayLine(language: language) }

    var body: some View {
        Text(line)
            .font(NorthStarType.display(22, weight: .medium))
            .foregroundStyle(Color.northStarParchment)
            .accessibilityIdentifier("identityGreeting.line")
            .accessibilityLabel(model.lineEn)
            .opacity(inkVisible || !animateOnAppear ? 1 : 0)
            .offset(y: inkVisible || !animateOnAppear ? 0 : 6)
            .onAppear {
                guard animateOnAppear else {
                    inkVisible = true
                    return
                }
                // One-shot ink-fade only — no repeating animation loops.
                withAnimation(.easeOut(duration: 0.7)) {
                    inkVisible = true
                }
            }
            .accessibilityIdentifier("identityGreeting.view")
    }
}
