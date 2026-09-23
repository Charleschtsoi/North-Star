import SwiftUI
import SwiftData

/// Conversational Q&A chat for Explore — cites 八字 / 紫微 facts (NS-44).
struct ExploreQAChatView: View {
    @ObservedObject var store: ExploreQAStore
    @EnvironmentObject private var environment: AppEnvironment
    @EnvironmentObject private var activeProfileStore: ActiveProfileStore
    @EnvironmentObject private var entitlements: EntitlementStore
    @Query private var profiles: [LocalUserProfile]
    @Environment(\.dismiss) private var dismiss

    private var profile: LocalUserProfile? { activeProfileStore.resolve(from: profiles) }

    var body: some View {
        ZStack {
            InkWashBackground(accent: .northStarGold)
            VStack(spacing: 0) {
                messageList
                if let error = store.errorMessage {
                    Text(error)
                        .font(NorthStarType.caption(12))
                        .foregroundStyle(Color.northStarCinnabar)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                }
                composer
            }
        }
        .navigationTitle("問問你的盤")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("關閉") { dismiss() }
                    .foregroundStyle(Color.northStarGold)
            }
        }
        .sheet(isPresented: $store.showPaywall) {
            SoftPaywallView(highlight: .deepAI) {
                store.showPaywall = false
                Task { await store.refreshQuota() }
            }
            .environmentObject(entitlements)
        }
        .onAppear {
            store.configure(
                client: environment.apiClient,
                accessTokenProvider: { environment.authSessionStore.bearerToken }
            )
            Task { await store.refreshQuota() }
        }
        .accessibilityIdentifier("explore.qa.chat")
    }

    private var messageList: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 16) {
                    if store.messages.isEmpty {
                        emptyHint
                    }
                    ForEach(store.messages) { message in
                        messageBubble(message)
                            .id(message.id)
                    }
                    if store.isSending {
                        Text("整理你的盤……")
                            .font(NorthStarType.caption(12))
                            .foregroundStyle(Color.northStarParchment.opacity(0.5))
                            .id("sending")
                    }
                }
                .padding(20)
            }
            .onChange(of: store.messages.count) { _, _ in
                if let last = store.messages.last {
                    withAnimation { proxy.scrollTo(last.id, anchor: .bottom) }
                }
            }
        }
    }

    private var emptyHint: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let identity = resolvedIdentity {
                Text(identity.summary)
                    .font(NorthStarType.display(22))
                    .foregroundStyle(Color.northStarParchment)
            }
            Text("問事業、感情節奏、或某顆星在你盤上的意思。答案會點名八字與紫微的事實。")
                .font(NorthStarType.body(15))
                .foregroundStyle(Color.northStarParchment.opacity(0.7))
                .fixedSize(horizontal: false, vertical: true)
            Text(quotaCaption)
                .font(NorthStarType.caption(12))
                .foregroundStyle(Color.northStarGold.opacity(0.85))
        }
        .padding(.vertical, 8)
    }

    private func messageBubble(_ message: ExploreQAMessage) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(message.role == .user ? "你" : Brand.appName)
                .font(NorthStarType.caption(11))
                .foregroundStyle(Color.northStarGold.opacity(0.8))
                .tracking(1)
            Text(message.text)
                .font(NorthStarType.body(16))
                .foregroundStyle(Color.northStarParchment.opacity(message.role == .user ? 0.9 : 0.85))
                .fixedSize(horizontal: false, vertical: true)
            if !message.citations.isEmpty {
                citationRow(message.citations)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 4, style: .continuous)
                .fill(
                    message.role == .user
                        ? Color.northStarCinnabar.opacity(0.12)
                        : Color.northStarParchment.opacity(0.06)
                )
        )
    }

    private func citationRow(_ citations: [ExploreQACitationDTO]) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("盤上依據")
                .font(NorthStarType.caption(10))
                .foregroundStyle(Color.northStarGold.opacity(0.7))
            ForEach(citations.prefix(4)) { cite in
                Text("\(systemLabel(cite.system)) · \(cite.label)：\(cite.value)")
                    .font(NorthStarType.caption(11))
                    .foregroundStyle(Color.northStarParchment.opacity(0.55))
            }
        }
        .padding(.top, 4)
    }

    private var composer: some View {
        HStack(alignment: .bottom, spacing: 10) {
            TextField("問你的盤……", text: $store.draft, axis: .vertical)
                .lineLimit(1...4)
                .font(NorthStarType.body(16))
                .foregroundStyle(Color.northStarParchment)
                .padding(12)
                .background(
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .stroke(Color.northStarGold.opacity(0.3), lineWidth: 1)
                )
                .accessibilityIdentifier("explore.qa.input")

            Button {
                Task { await store.send(facts: currentFacts()) }
            } label: {
                Image(systemName: "arrow.up.circle.fill")
                    .font(.system(size: 28))
                    .foregroundStyle(
                        store.draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                            || store.isSending
                            ? Color.northStarParchment.opacity(0.3)
                            : Color.northStarCinnabar
                    )
            }
            .disabled(
                store.draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                    || store.isSending
            )
            .accessibilityIdentifier("explore.qa.send")
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(Color.black.opacity(0.35))
    }

    private var quotaCaption: String {
        if entitlements.isPremium || store.quota?.isPremium == true {
            return "星命版 · 無限提問"
        }
        if let remaining = store.quota?.remaining, let limit = store.quota?.limit {
            return "免費剩餘 \(remaining)/\(limit)"
        }
        return "免費每日有限提問"
    }

    private func systemLabel(_ system: String) -> String {
        switch system {
        case "bazi": return "八字"
        case "ziwei": return "紫微"
        case "dual": return "雙盤"
        default: return system
        }
    }

    private var resolvedIdentity: DualIdentitySummary? {
        let natal: NatalBaZi? = {
            guard let profile else { return nil }
            if let data = profile.cachedNatalJSON,
               let decoded = try? JSONDecoder().decode(NatalBaZi.self, from: data) {
                return decoded
            }
            return NatalBaZiCaster.cast(from: profile)
        }()
        return DualIdentitySummary.resolve(
            chart: environment.chart,
            natal: natal,
            profile: profile
        )
    }

    private func currentFacts() -> ExploreQAChartFacts {
        ExploreQAStore.chartFacts(identity: resolvedIdentity)
    }
}
