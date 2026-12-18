import SwiftUI

/// NS-143 — in-app 「稍後再看」 control after open-from-push (matching notif action).
///
/// Soft agency defer when the user landed on Daily from a morning nudge but
/// isn't ready to finish the ritual. Hidden when ritual-done or snooze already
/// used. Never FOMO / streak copy.
struct MorningSnoozeBanner: View {
    let language: AppPreferencesStore.Language
    let onSnooze: () -> Void

    private var copy: MorningSnoozeCopy.Resolved {
        MorningSnoozeCopy.resolve(language: language)
    }

    var body: some View {
        Button(action: onSnooze) {
            HStack(spacing: 8) {
                Text(copy.action)
                    .font(NorthStarType.body(15, weight: .medium))
                    .foregroundStyle(Color.northStarParchment)
                Text(copy.remindLater)
                    .font(NorthStarType.caption(12))
                    .foregroundStyle(Color.northStarGold.opacity(0.8))
                    .lineLimit(1)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("morningSnooze.banner")
        .accessibilityLabel(copy.action)
        .accessibilityHint(copy.remindLater)
    }
}
