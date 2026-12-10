import SwiftUI

/// Bugün ekranındaki mini seri satırı: süren seri varsa sıradaki bölüm, yoksa serilere giriş.
/// Görsel yok; liste satırları gibi düz metin.
struct SeriesTodayRow: View {
    /// Okunabilen seriler; Bugün ekranı yükler (boş satıra bağlı bir `.task` hiç çalışmaz).
    let catalog: [SeriesOverview]

    @Environment(AppModel.self) private var model

    var body: some View {
        Group {
            if let active = activeOverview {
                NavigationLink {
                    SeriesDetailView(seriesID: active.id)
                } label: {
                    row(title: active.series.title, detail: activeDetail(active))
                }
                .buttonStyle(.pressable)
            } else if !catalog.isEmpty {
                NavigationLink {
                    SeriesListView()
                } label: {
                    row(title: String(localized: "Mini seriler"), detail: String(localized: "Bir konuyu birkaç sabahta öğren"))
                }
                .buttonStyle(.pressable)
            }
        }
    }

    private var activeOverview: SeriesOverview? {
        guard let id = model.series.activeSeriesID else { return nil }
        return catalog.first { $0.id == id }
    }

    private func activeDetail(_ overview: SeriesOverview) -> String {
        let next = min(model.series.nextPosition(for: overview.id), overview.episodeCount)
        let position = String(localized: "Mini seri · Bölüm \(next)/\(overview.episodeCount)")
        if !model.canRead(episode: next, of: overview.id) {
            return position + " · " + String(localized: "Devamı Premium'da")
        }
        return position
    }

    private func row(title: String, detail: String) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 6) {
                Text(title)
                    .displayFont(22, relativeTo: .headline)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                Text(detail)
                    .font(.ui(15, relativeTo: .subheadline))
                    .foregroundStyle(Palette.rose)
            }
            Spacer(minLength: 8)
            Image(systemName: "chevron.forward")
                .scaledFont(14, weight: .medium, relativeTo: .subheadline)
                .foregroundStyle(Palette.coffeeSecondary)
                .accessibilityHidden(true)
        }
        .foregroundStyle(Palette.coffee)
        .padding(.vertical, 20)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

/// Bütün mini seriler: başlık, kısa özet ve bölüm sayısı.
struct SeriesListView: View {
    @Environment(AppModel.self) private var model
    @State private var catalog: [SeriesOverview]?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Text("Mini seriler")
                    .displayFont(38, relativeTo: .largeTitle)
                    .lineSpacing(0)
                Text("Bir konuyu birkaç sabaha yayan kısa seriler. Başladığın serinin her sabah bir bölümü sayına gelir.")
                    .font(.ui(17, relativeTo: .body))
                    .foregroundStyle(Palette.coffeeSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 8)
                    .padding(.bottom, 12)

                if let catalog {
                    if catalog.isEmpty {
                        Text("Şu an okunabilecek bir seri yok. Yeni seriler geldikçe burada görünür.")
                            .font(.ui(17, relativeTo: .body))
                            .foregroundStyle(Palette.coffeeSecondary)
                            .padding(.top, 16)
                    }
                    ForEach(catalog) { overview in
                        NavigationLink {
                            SeriesDetailView(seriesID: overview.id)
                        } label: {
                            SeriesRow(overview: overview)
                        }
                        .buttonStyle(.pressable)
                    }
                } else {
                    ProgressView()
                        .frame(maxWidth: .infinity, minHeight: 160)
                }
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 16)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(Palette.cream.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
        .task(id: model.preferences.readingLanguage) {
            catalog = (try? await model.seriesCatalog()) ?? []
        }
    }
}

/// Seri listesindeki bir seri.
struct SeriesRow: View {
    let overview: SeriesOverview

    @Environment(AppModel.self) private var model

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(overview.series.title)
                .displayFont(24, relativeTo: .headline)
                .lineSpacing(0)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
            Text(overview.series.summary)
                .font(.ui(15, relativeTo: .subheadline))
                .foregroundStyle(Palette.coffeeSecondary)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
            Text(status)
                .font(.ui(15, relativeTo: .subheadline))
                .foregroundStyle(Palette.rose)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .foregroundStyle(Palette.coffee)
        .padding(.vertical, 18)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    private var status: String {
        let count = String(localized: "\(overview.episodeCount) bölüm")
        if model.series.isFinished(overview.id) {
            return count + " · " + String(localized: "Bitirdin")
        }
        if model.series.activeSeriesID == overview.id {
            return count + " · " + String(localized: "Okuyorsun")
        }
        return count
    }
}

/// Bir seri: özet, bölümler ve seriye başlama ya da bırakma.
struct SeriesDetailView: View {
    let seriesID: String

    @Environment(AppModel.self) private var model
    @State private var overview: SeriesOverview?
    @State private var isLoaded = false
    @State private var isShowingPaywall = false
    @State private var isConfirmingSwitch = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                if let overview {
                    content(overview)
                } else if isLoaded {
                    Text("Bu seri şu an okunamıyor.")
                        .font(.ui(17, relativeTo: .body))
                        .foregroundStyle(Palette.coffeeSecondary)
                } else {
                    ProgressView()
                        .frame(maxWidth: .infinity, minHeight: 160)
                }
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 16)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(Palette.cream.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
        .task(id: model.preferences.readingLanguage) {
            overview = try? await model.seriesOverview(id: seriesID)
            isLoaded = true
        }
        .sheet(isPresented: $isShowingPaywall) {
            PaywallView(reason: .series)
                .font(.ui(17))
                .lineSpacing(Theme.lineSpacing)
                .foregroundStyle(Palette.coffee)
        }
        .confirmationDialog("Başka bir seriyi okuyorsun", isPresented: $isConfirmingSwitch, titleVisibility: .visible) {
            Button("Bu seriye geç") { model.startSeries(seriesID) }
            Button("Vazgeç", role: .cancel) {}
        } message: {
            Text("Bıraktığın serideki ilerlemen saklanır; istediğinde kaldığın yerden dönebilirsin.")
        }
    }

    @ViewBuilder
    private func content(_ overview: SeriesOverview) -> some View {
        let isActive = model.series.activeSeriesID == seriesID
        let isStarted = model.series.progress(for: seriesID) != nil
        let isFinished = model.series.isFinished(seriesID)
        let next = model.series.nextPosition(for: seriesID)

        Text("Mini seri · \(overview.episodeCount) bölüm")
            .font(.ui(15, weight: .medium, relativeTo: .subheadline))
            .foregroundStyle(Palette.rose)
        Text(overview.series.title)
            .displayFont(38, relativeTo: .largeTitle)
            .lineSpacing(0)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, 8)
        Text(overview.series.summary)
            .font(.ui(17, relativeTo: .body))
            .foregroundStyle(Palette.coffee)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, 12)

        Text(statusText(isActive: isActive, isFinished: isFinished, next: next))
            .font(.ui(15, relativeTo: .subheadline))
            .foregroundStyle(Palette.coffeeSecondary)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, 16)

        if !isActive && !isFinished {
            Button {
                if model.series.activeSeriesID == nil {
                    model.startSeries(seriesID)
                } else {
                    isConfirmingSwitch = true
                }
            } label: {
                Text(isStarted ? "Seriye dön" : "Seriye başla")
            }
            .buttonStyle(.pill)
            .padding(.top, 20)
        }

        SectionHeading(String(localized: "Bölümler"))
            .padding(.top, 32)
            .padding(.bottom, 4)

        ForEach(Array(overview.episodes.enumerated()), id: \.element.id) { index, episode in
            let position = index + 1
            if isStarted && model.canRead(episode: position, of: seriesID) {
                NavigationLink {
                    SeriesEpisodeView(story: episode)
                } label: {
                    EpisodeRow(position: position, story: episode, state: position < next ? .done : .open)
                }
                .buttonStyle(.pressable)
            } else if isStarted && position == next {
                Button {
                    isShowingPaywall = true
                } label: {
                    EpisodeRow(position: position, story: episode, state: .locked)
                }
                .buttonStyle(.pressable)
                .accessibilityHint(Text("Premium ile açılır"))
            } else {
                EpisodeRow(position: position, story: episode, state: .upcoming)
            }
        }

        if isActive {
            Button("Seriyi bırak") { model.leaveSeries() }
                .font(.ui(15, relativeTo: .subheadline))
                .foregroundStyle(Palette.coffeeSecondary)
                .underline()
                .frame(maxWidth: .infinity)
                .padding(.top, 24)
        }
    }

    private func statusText(isActive: Bool, isFinished: Bool, next: Int) -> String {
        if isFinished {
            return String(localized: "Bu seriyi bitirdin. Bölümlere istediğin zaman dönebilirsin.")
        }
        if isActive {
            if !model.canRead(episode: next, of: seriesID) {
                return String(localized: "İlk bölümü okudun. Devamı Premium ile her sabah sayına gelir.")
            }
            return String(localized: "Okuyorsun. Her sabah “Sana göre” yerine sıradaki bölüm sayına gelir; bugünün bölümünü burada da okuyabilirsin.")
        }
        return String(localized: "Başlayınca her sabah bir bölüm sayına gelir. İlk bölüm ücretsiz.")
    }
}

private struct EpisodeRow: View {
    enum RowState { case done, open, locked, upcoming }

    let position: Int
    let story: Story
    let state: RowState

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 14) {
            Text(position, format: .number)
                .font(.ui(17, weight: .semibold, relativeTo: .headline))
                .foregroundStyle(state == .upcoming ? Palette.coffeeSecondary : Palette.rose)
                .frame(minWidth: 22, alignment: .leading)
            VStack(alignment: .leading, spacing: 6) {
                Text(story.title)
                    .font(.ui(17, weight: .medium, relativeTo: .body))
                    .foregroundStyle(state == .upcoming ? Palette.coffeeSecondary : Palette.coffee)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                Text(story.readingSeconds.readingDurationText)
                    .font(.ui(14, relativeTo: .footnote))
                    .foregroundStyle(Palette.coffeeSecondary)
            }
            Spacer(minLength: 8)
            switch state {
            case .done:
                Image(systemName: "checkmark")
                    .scaledFont(14, weight: .semibold, relativeTo: .subheadline)
                    .foregroundStyle(Palette.sageDeep)
                    .accessibilityLabel(Text("Okundu"))
            case .locked:
                Image(systemName: "lock.fill")
                    .scaledFont(14, relativeTo: .subheadline)
                    .foregroundStyle(Palette.coffeeSecondary)
                    .accessibilityLabel(Text("Premium"))
            case .open:
                Image(systemName: "chevron.forward")
                    .scaledFont(14, weight: .medium, relativeTo: .subheadline)
                    .foregroundStyle(Palette.coffeeSecondary)
                    .accessibilityHidden(true)
            case .upcoming:
                EmptyView()
            }
        }
        .padding(.vertical, 14)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

/// Seri sayfasından açılan tek bölüm: sayıdan bağımsız okunur, kaydedilebilir.
struct SeriesEpisodeView: View {
    let story: Story

    @Environment(AppModel.self) private var model
    @State private var openedAt = Date.now

    var body: some View {
        ScrollView {
            StoryPageView(story: story)
                .padding(.horizontal, 24)
                .padding(.vertical, 16)
        }
        .background(Palette.cream.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                let isSaved = model.saved.isSaved(story.id, kind: .story)
                Button {
                    model.toggleSaved(story)
                } label: {
                    Image(systemName: isSaved ? "bookmark.fill" : "bookmark")
                }
                .accessibilityLabel(isSaved ? "Kayıtlardan kaldır" : "Kaydet")
            }
        }
        .onAppear { openedAt = .now }
        .onDisappear { model.finishEpisode(story, seconds: Date.now.timeIntervalSince(openedAt)) }
    }
}
