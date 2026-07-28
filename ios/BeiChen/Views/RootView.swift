import SwiftUI

struct RootView: View {
    @EnvironmentObject private var environment: AppEnvironment

    var body: some View {
        NavigationStack {
            ZStack {
                Color.beichenInk
                    .ignoresSafeArea()

                VStack(spacing: 28) {
                    brandHeader
                    statusCard
                    Button(action: refresh) {
                        Text("Check API Health")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(Color.beichenCinnabar)
                    .disabled(environment.healthStatus == .checking)

                    Text("NS-01 scaffold · SwiftUI + Combine + SwiftData")
                        .font(.caption)
                        .foregroundStyle(Color.beichenGold.opacity(0.8))
                }
                .padding(24)
            }
            .navigationTitle("北辰")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(Color.beichenInk, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbarColorScheme(.dark, for: .navigationBar)
        }
        .task {
            await environment.refreshHealth()
        }
    }

    private var brandHeader: some View {
        VStack(spacing: 8) {
            Text("北辰")
                .font(.system(size: 48, weight: .semibold, design: .serif))
                .foregroundStyle(Color.beichenParchment)
            Text("BěiChén · North Star")
                .font(.subheadline)
                .foregroundStyle(Color.beichenGold)
            Text("八字 + 紫微")
                .font(.footnote)
                .foregroundStyle(Color.beichenParchment.opacity(0.7))
        }
    }

    private var statusCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("Environment", systemImage: "leaf")
                .font(.caption)
                .foregroundStyle(Color.beichenGold)
            Text(environment.stage.rawValue.uppercased())
                .font(.title3.weight(.semibold))
                .foregroundStyle(Color.beichenParchment)
            Text(environment.apiBaseURL.absoluteString)
                .font(.caption.monospaced())
                .foregroundStyle(Color.beichenParchment.opacity(0.7))
                .textSelection(.enabled)

            Divider().overlay(Color.beichenGold.opacity(0.3))

            switch environment.healthStatus {
            case .unknown:
                Text("API status unknown")
                    .foregroundStyle(Color.beichenParchment.opacity(0.7))
            case .checking:
                ProgressView()
                    .tint(Color.beichenCinnabar)
            case .healthy(let service, let env):
                Text("Connected to \(service) (\(env))")
                    .foregroundStyle(Color.beichenParchment)
            case .unhealthy(let message):
                Text(message)
                    .foregroundStyle(Color.beichenCinnabar)
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color.beichenInkElevated)
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(Color.beichenGold.opacity(0.25), lineWidth: 1)
                )
        )
    }

    private func refresh() {
        Task {
            await environment.refreshHealth()
        }
    }
}

#Preview {
    RootView()
        .environmentObject(
            AppEnvironment(
                stage: .dev,
                apiBaseURL: URL(string: "http://127.0.0.1:8000")!
            )
        )
}
