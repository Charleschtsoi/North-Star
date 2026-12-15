import SwiftUI

/// One-time soft offer to leave 「昨夜所念」 after first 「今日已讀」 (NS-140).
///
/// Always dismissible 「先不用」. Never schedules pushes or invents streaks.
struct MorningSeedSheet: View {
    let language: AppPreferencesStore.Language
    let reduceMotion: Bool
    let onSave: (String) -> Void
    let onDismiss: () -> Void

    @State private var draft: String = ""

    var body: some View {
        ZStack {
            InkWashBackground(accent: .northStarGold)
            VStack(alignment: .leading, spacing: 0) {
                Text(headline)
                    .font(NorthStarType.display(26, weight: .medium))
                    .foregroundStyle(Color.northStarParchment)
                    .accessibilityIdentifier("morningSeed.sheet.headline")
                    .accessibilityAddTraits(.isHeader)

                Text(bodyCopy)
                    .font(NorthStarType.body(15))
                    .foregroundStyle(Color.northStarParchment.opacity(0.72))
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 10)
                    .accessibilityIdentifier("morningSeed.sheet.body")

                TextField(placeholder, text: $draft, axis: .vertical)
                    .lineLimit(2...3)
                    .font(NorthStarType.body(15))
                    .foregroundStyle(Color.northStarParchment)
                    .padding(.vertical, 12)
                    .padding(.horizontal, 14)
                    .background(Color.northStarInk.opacity(0.35))
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .padding(.top, 22)
                    .onChange(of: draft) { _, value in
                        let maxLen = MorningSeed.maxLength(for: language)
                        if value.count > maxLen {
                            draft = String(value.prefix(maxLen))
                        }
                    }
                    .accessibilityIdentifier("morningSeed.sheet.field")

                Text(counterHint)
                    .font(NorthStarType.caption(11))
                    .foregroundStyle(Color.northStarParchment.opacity(0.45))
                    .padding(.top, 6)
                    .accessibilityIdentifier("morningSeed.sheet.counter")

                Spacer(minLength: 24)

                Button(action: save) {
                    Text(saveLabel)
                }
                .buttonStyle(NorthStarPrimaryButtonStyle())
                .disabled(!canSave)
                .accessibilityIdentifier("morningSeed.sheet.save")

                Button(action: onDismiss) {
                    Text(dismissLabel)
                        .font(NorthStarType.body(15, weight: .medium))
                        .foregroundStyle(Color.northStarParchment.opacity(0.75))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                }
                .padding(.top, 8)
                .accessibilityIdentifier("morningSeed.sheet.dismiss")
                .accessibilityLabel(MorningSeed.Copy.dismissEn)
            }
            .padding(.horizontal, 24)
            .padding(.top, 36)
            .padding(.bottom, 28)
        }
        .accessibilityIdentifier("morningSeed.sheet")
        .transaction { txn in
            if reduceMotion { txn.animation = nil }
        }
    }

    private var canSave: Bool {
        MorningSeed.normalize(draft, language: language) != nil
    }

    private func save() {
        guard let normalized = MorningSeed.normalize(draft, language: language) else { return }
        onSave(normalized)
    }

    private var headline: String {
        language == .en ? MorningSeed.Copy.sheetHeadlineEn : MorningSeed.Copy.sheetHeadlineZh
    }

    private var bodyCopy: String {
        language == .en ? MorningSeed.Copy.sheetBodyEn : MorningSeed.Copy.sheetBodyZh
    }

    private var dismissLabel: String {
        language == .en ? MorningSeed.Copy.dismissEn : MorningSeed.Copy.dismissZh
    }

    private var saveLabel: String {
        language == .en ? MorningSeed.Copy.saveEn : MorningSeed.Copy.saveZh
    }

    private var placeholder: String {
        language == .en ? MorningSeed.Copy.placeholderEn : MorningSeed.Copy.placeholderZh
    }

    private var counterHint: String {
        let maxLen = MorningSeed.maxLength(for: language)
        if language == .en {
            return "\(draft.count)/\(maxLen)"
        }
        return "\(draft.count)/\(maxLen) 字"
    }
}
