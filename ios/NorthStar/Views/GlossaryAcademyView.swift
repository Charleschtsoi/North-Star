import SwiftUI

/// Explore 命理學堂 — glossary categories + 八字 vs 紫微 guide (NS-47).
struct GlossaryAcademyView: View {
    @EnvironmentObject private var environment: AppEnvironment
    @StateObject private var service: GlossaryService
    @State private var catalog: GlossaryCatalogDTO?
    @State private var appear = false
    @State private var loadError: String?

    init(client: APIClient) {
        _service = StateObject(wrappedValue: GlossaryService(client: client))
    }

    var body: some View {
        ZStack {
            InkWashBackground(accent: .northStarGold)
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 28) {
                    header
                    if let catalog {
                        comparisonGuide(catalog.guides)
                        section(title: "八字基礎", system: "bazi", catalog: catalog)
                        section(title: "紫微基礎", system: "ziwei", catalog: catalog)
                    } else if loadError != nil {
                        Text("詞條暫時無法載入。先用離線目錄。")
                            .font(NorthStarType.body(14))
                            .foregroundStyle(Color.northStarParchment.opacity(0.6))
                    } else {
                        Text("整理詞條…")
                            .font(NorthStarType.body(14))
                            .foregroundStyle(Color.northStarParchment.opacity(0.55))
                    }
                }
                .padding(.horizontal, 22)
                .padding(.top, 8)
                .padding(.bottom, 48)
            }
        }
        .navigationTitle("命理學堂")
        .navigationBarTitleDisplayMode(.inline)
        .accessibilityIdentifier("explore.glossary.academy")
        .task {
            service.configure(client: environment.apiClient)
            await load()
            withAnimation(.easeOut(duration: 0.55)) { appear = true }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("命理學堂")
                .font(NorthStarType.display(30))
                .foregroundStyle(Color.northStarParchment)
            Text("把盤上的字，變成你讀得懂的語言。")
                .font(NorthStarType.body(15))
                .foregroundStyle(Color.northStarParchment.opacity(0.7))
                .opacity(appear ? 1 : 0)
        }
    }

    @ViewBuilder
    private func comparisonGuide(_ guides: [GlossaryGuideDTO]) -> some View {
        if let guide = guides.first(where: { $0.id == "bazi_vs_ziwei" }) ?? guides.first {
            NavigationLink {
                GlossaryEntryView(entryKey: guide.entryKey, titleHint: guide.titleZh)
                    .environmentObject(environment)
            } label: {
                VStack(alignment: .leading, spacing: 10) {
                    Text(guide.titleZh)
                        .font(NorthStarType.display(22))
                        .foregroundStyle(Color.northStarParchment)
                    Text(guide.summaryZh)
                        .font(NorthStarType.body(15))
                        .foregroundStyle(Color.northStarParchment.opacity(0.72))
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(18)
                .frame(maxWidth: .infinity, alignment: .leading)
                .overlay(
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .stroke(Color.northStarCinnabar.opacity(0.45), lineWidth: 1)
                )
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("explore.glossary.compare")
        }
    }

    private func section(title: String, system: String, catalog: GlossaryCatalogDTO) -> some View {
        let items = catalog.categories.filter { $0.system == system }
        return VStack(alignment: .leading, spacing: 14) {
            Text(title)
                .font(NorthStarType.caption(12))
                .foregroundStyle(Color.northStarGold)
                .tracking(2)
            ForEach(items) { cat in
                NavigationLink {
                    GlossaryEntryView(entryKey: cat.entryKey, titleHint: cat.titleZh)
                        .environmentObject(environment)
                } label: {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(cat.titleZh)
                            .font(NorthStarType.display(20))
                            .foregroundStyle(Color.northStarParchment)
                        Text(cat.summaryZh)
                            .font(NorthStarType.body(14))
                            .foregroundStyle(Color.northStarParchment.opacity(0.65))
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 6)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("explore.glossary.category.\(cat.id)")
            }
        }
        .opacity(appear ? 1 : 0)
    }

    private func load() async {
        do {
            catalog = try await service.catalog()
            loadError = nil
        } catch {
            catalog = GlossaryService.localFallbackCatalog
            loadError = error.localizedDescription
        }
    }
}

/// Single glossary Markdown entry screen.
struct GlossaryEntryView: View {
    let entryKey: String
    var titleHint: String = ""

    @EnvironmentObject private var environment: AppEnvironment
    @State private var entry: GlossaryEntryDTO?
    @State private var loading = true

    var body: some View {
        ZStack {
            InkWashBackground(accent: .northStarGold)
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 18) {
                    Text(entry?.titleZh ?? titleHint)
                        .font(NorthStarType.display(28))
                        .foregroundStyle(Color.northStarParchment)
                    if loading && entry == nil {
                        Text("載入詞條…")
                            .font(NorthStarType.body(14))
                            .foregroundStyle(Color.northStarParchment.opacity(0.55))
                    } else if let body = entry?.bodyMd {
                        Text(Self.plainBody(from: body))
                            .font(NorthStarType.body(16))
                            .foregroundStyle(Color.northStarParchment.opacity(0.9))
                            .lineSpacing(6)
                            .fixedSize(horizontal: false, vertical: true)
                    } else {
                        Text("這則詞條暫時找不到。回命盤再點一次，或稍後重試。")
                            .font(NorthStarType.body(15))
                            .foregroundStyle(Color.northStarParchment.opacity(0.65))
                    }
                }
                .padding(22)
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .accessibilityIdentifier("explore.glossary.entry")
        .task(id: entryKey) {
            loading = true
            let service = GlossaryService(client: environment.apiClient)
            entry = try? await service.entry(key: entryKey)
            loading = false
        }
    }

    /// Lightweight Markdown → plain text for SwiftUI Text (no full MD engine).
    static func plainBody(from markdown: String) -> String {
        var lines: [String] = []
        for raw in markdown.split(separator: "\n", omittingEmptySubsequences: false) {
            var line = String(raw)
            if line.hasPrefix("#") {
                line = line.replacingOccurrences(of: #"^#+\s*"#, with: "", options: .regularExpression)
            }
            line = line.replacingOccurrences(of: "**", with: "")
            line = line.replacingOccurrences(of: "| --- |", with: "")
            if line.trimmingCharacters(in: .whitespaces).hasPrefix("|") {
                line = line
                    .replacingOccurrences(of: "|", with: " ")
                    .replacingOccurrences(of: "  ", with: " ")
                    .trimmingCharacters(in: .whitespaces)
            }
            lines.append(line)
        }
        return lines.joined(separator: "\n")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

/// Chart-tap CTA that opens 命理學堂 for a resolved term (NS-47 AC3).
struct GlossaryLearnMoreLink: View {
    let term: String
    var systemHint: String? = nil
    var label: String = "命理學堂 · 學多一點"

    @EnvironmentObject private var environment: AppEnvironment
    @State private var entryKey: String?
    @State private var ready = false

    var body: some View {
        Group {
            if let entryKey {
                NavigationLink {
                    GlossaryEntryView(entryKey: entryKey, titleHint: term)
                        .environmentObject(environment)
                } label: {
                    linkLabel
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("chart.glossary.learn_more")
            } else if ready {
                // Calm stub when term has no CMS entry yet.
                Text("命理學堂尚無此詞 · \(term)")
                    .font(NorthStarType.caption(12))
                    .foregroundStyle(Color.northStarParchment.opacity(0.4))
            } else {
                Text(label)
                    .font(NorthStarType.caption(12))
                    .foregroundStyle(Color.northStarGold.opacity(0.5))
            }
        }
        .task(id: "\(term)|\(systemHint ?? "")") {
            ready = false
            entryKey = nil
            let service = GlossaryService(client: environment.apiClient)
            if let resolved = try? await service.resolve(term: term, system: systemHint),
               resolved.found,
               let key = resolved.entryKey {
                entryKey = key
            } else {
                // Local alias fallback when offline — major stars / palaces.
                entryKey = Self.localKey(for: term, system: systemHint)
            }
            ready = true
        }
    }

    private var linkLabel: some View {
        HStack(spacing: 6) {
            Text(label)
                .font(NorthStarType.caption(12))
                .foregroundStyle(Color.northStarGold)
            Image(systemName: "arrow.right")
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(Color.northStarCinnabar)
        }
        .padding(.top, 4)
    }

    static func localKey(for term: String, system: String?) -> String? {
        let t = term.trimmingCharacters(in: .whitespacesAndNewlines)
        let stars: Set<String> = [
            "紫微", "天機", "太陽", "武曲", "天同", "廉貞",
            "天府", "太陰", "貪狼", "巨門", "天相", "天梁", "七殺", "破軍",
        ]
        let palaces: Set<String> = [
            "命宮", "兄弟", "夫妻", "子女", "財帛", "疾厄",
            "遷移", "交友", "官祿", "事業", "田宅", "福德", "父母",
        ]
        if stars.contains(t) { return "ziwei.star.\(t)" }
        if t == "事業" { return "ziwei.palace.官祿" }
        if palaces.contains(t) {
            return "ziwei.palace.\(t)"
        }
        if system == "bazi" {
            let shishen: Set<String> = [
                "比肩", "劫財", "食神", "傷官", "偏財", "正財",
                "七殺", "正官", "偏印", "正印",
            ]
            if shishen.contains(t) { return "bazi.shishen" }
            return "bazi.shensha"
        }
        return nil
    }
}
