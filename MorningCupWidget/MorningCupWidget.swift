import SwiftUI
import WidgetKit

@main
struct MorningCupWidgetBundle: WidgetBundle {
    var body: some Widget {
        MorningCupWidget()
        ReadingLiveActivity()
    }
}

/// Günün sayısının durumu ve okumaya devam bağlantısı. Widget olmadan da uygulama eksiksiz çalışır.
struct MorningCupWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: WidgetSnapshot.widgetKind, provider: Provider()) { entry in
            MorningCupWidgetView(entry: entry)
                .containerBackground(Palette.cream, for: .widget)
                .widgetURL(WidgetSnapshot.continueReadingURL)
        }
        .configurationDisplayName("Today’s Cup")
        .description("Günün sayısı ve kaldığın yer.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular, .accessoryCircular, .accessoryInline])
    }
}

// MARK: - Zaman çizelgesi

struct Entry: TimelineEntry {
    let date: Date
    let snapshot: WidgetSnapshot?

    /// Widget'ın göstereceği durum. Özet başka bir güne aitse yeni gün başlamıştır.
    var state: State {
        guard let snapshot, snapshot.dayKey == WidgetSnapshot.dayKey(for: date) else { return .newDay }
        if snapshot.status == .delayed { return .delayed }
        if snapshot.isCompleted { return .completed(snapshot) }
        if snapshot.isStarted { return .inProgress(snapshot) }
        return .ready(snapshot)
    }

    enum State {
        /// Bugün uygulama henüz açılmadı; sayı ilk açılışta hazırlanır.
        case newDay
        case delayed
        case ready(WidgetSnapshot)
        case inProgress(WidgetSnapshot)
        case completed(WidgetSnapshot)
    }
}

struct Provider: TimelineProvider {
    private let store = WidgetSnapshotStore()

    func placeholder(in context: Context) -> Entry {
        Entry(date: .now, snapshot: .preview)
    }

    func getSnapshot(in context: Context, completion: @escaping (Entry) -> Void) {
        let snapshot = context.isPreview ? .preview : store.load()
        completion(Entry(date: .now, snapshot: snapshot))
    }

    /// Şimdiki durum ve gece yarısı: yeni gün başlayınca widget "yeni sayın hazır" der.
    /// Okuma ilerledikçe uygulama widget'ı ayrıca yeniler.
    func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>) -> Void) {
        let now = Date.now
        let snapshot = store.load()
        let midnight = Calendar.current.nextDate(after: now, matching: DateComponents(hour: 0, minute: 0), matchingPolicy: .nextTime) ?? now.addingTimeInterval(86_400)
        let entries = [Entry(date: now, snapshot: snapshot), Entry(date: midnight, snapshot: snapshot)]
        completion(Timeline(entries: entries, policy: .after(midnight.addingTimeInterval(60))))
    }
}

extension WidgetSnapshot {
    static let preview = WidgetSnapshot(
        dayKey: WidgetSnapshot.dayKey(for: .now),
        status: .ready,
        estimatedMinutes: 8,
        pageCount: 7,
        currentPage: 2,
        isStarted: true,
        nextKicker: String(localized: "Sana göre"),
        nextTitle: String(localized: "Uykunun hafızayı nasıl düzenlediği")
    )
}

// MARK: - Görünümler

struct MorningCupWidgetView: View {
    let entry: Entry

    @Environment(\.widgetFamily) private var family

    var body: some View {
        switch family {
        case .accessoryRectangular: AccessoryView(state: entry.state)
        case .accessoryCircular: CircularView(state: entry.state)
        case .accessoryInline: InlineView(state: entry.state)
        case .systemMedium: MediumView(entry: entry)
        default: SmallView(entry: entry)
        }
    }
}

private struct SmallView: View {
    let entry: Entry

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Image(systemName: "cup.and.saucer.fill")
                    .foregroundStyle(Palette.rose)
                if let streak = entry.state.snapshot?.streakDays, streak > 1 {
                    // Sayı dilden bağımsızdır; alev simgesi seriyi anlatır.
                    Label("\(streak)", systemImage: "flame.fill")
                        .labelStyle(.titleAndIcon)
                        .scaledFont(11, weight: .semibold, relativeTo: .caption2)
                        .foregroundStyle(Palette.rose)
                        .accessibilityLabel(Text("Okuma serisi: \(streak)"))
                }
                Spacer()
                Text(entry.date, format: .dateTime.day().month(.abbreviated).locale(AppLocale.current))
                    .scaledFont(11, weight: .medium, relativeTo: .caption2)
                    .foregroundStyle(Palette.coffeeSecondary)
            }
            .scaledFont(16, relativeTo: .callout)

            Spacer(minLength: 0)

            Text(entry.state.headline)
                .scaledFont(20, design: .serif, relativeTo: .title3)
                .foregroundStyle(Palette.coffee)
                .lineLimit(3)
                .minimumScaleFactor(0.8)

            StatusLine(state: entry.state)
        }
    }
}

private struct MediumView: View {
    let entry: Entry

    var body: some View {
        HStack(alignment: .top, spacing: 16) {
            SmallView(entry: entry)
                .frame(maxWidth: .infinity, alignment: .leading)

            if let snapshot = entry.state.snapshot, let title = snapshot.nextTitle {
                VStack(alignment: .leading, spacing: 6) {
                    Text((snapshot.isCompleted ? String(localized: "Bugün okudun") : snapshot.nextKicker ?? String(localized: "Sıradaki")).uppercased(with: AppLocale.current))
                        .scaledFont(10, weight: .semibold, relativeTo: .caption2)
                        .tracking(1)
                        .foregroundStyle(Palette.rose)
                    Text(title)
                        .scaledFont(17, design: .serif, relativeTo: .body)
                        .foregroundStyle(Palette.coffee)
                        .lineLimit(4)
                    Spacer(minLength: 0)
                }
                .padding(12)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Palette.beige))
            }
        }
    }
}

private struct StatusLine: View {
    let state: Entry.State

    var body: some View {
        switch state {
        case .inProgress(let snapshot), .ready(let snapshot), .completed(let snapshot):
            VStack(alignment: .leading, spacing: 5) {
                ProgressView(value: snapshot.fractionRead)
                    .tint(snapshot.isCompleted ? Palette.sageDeep : Palette.rose)
                Text(state.detail)
                    .scaledFont(11, relativeTo: .caption2)
                    .foregroundStyle(Palette.coffeeSecondary)
            }
        case .newDay, .delayed:
            Text(state.detail)
                .scaledFont(11, relativeTo: .caption2)
                .foregroundStyle(Palette.coffeeSecondary)
        }
    }
}

private struct AccessoryView: View {
    let state: Entry.State

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            Label("Today’s Cup", systemImage: "cup.and.saucer.fill")
                .scaledFont(13, weight: .semibold, relativeTo: .footnote)
                .widgetAccentable()
            Text(state.headline)
                .scaledFont(13, relativeTo: .footnote)
                .lineLimit(1)
            Text(state.detail)
                .scaledFont(12, relativeTo: .caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
    }
}

/// Kilit ekranındaki yuvarlak widget: okunan bölümlerin halkası, ortasında fincan.
private struct CircularView: View {
    let state: Entry.State

    var body: some View {
        Gauge(value: state.snapshot?.fractionRead ?? 0) {
            Image(systemName: state.snapshot?.isCompleted == true ? "checkmark" : "cup.and.saucer.fill")
        }
        .gaugeStyle(.accessoryCircularCapacity)
        .widgetAccentable()
        .accessibilityLabel(Text("Today’s Cup"))
        .accessibilityValue(Text(state.headline))
    }
}

/// Saatin üstündeki tek satır: fincan ve kalınan yer.
private struct InlineView: View {
    let state: Entry.State

    var body: some View {
        Label(state.inlineText, systemImage: "cup.and.saucer.fill")
    }
}

extension Entry.State {
    /// Tek satıra sığan durum: okuma sürerken kalınan yer, diğer durumlarda başlık.
    var inlineText: String {
        switch self {
        case .inProgress, .ready: detail
        case .newDay, .delayed, .completed: headline
        }
    }

    var snapshot: WidgetSnapshot? {
        switch self {
        case .ready(let snapshot), .inProgress(let snapshot), .completed(let snapshot): snapshot
        case .newDay, .delayed: nil
        }
    }

    var headline: String {
        switch self {
        case .newDay: String(localized: "Bugünün fincanı seni bekliyor.")
        case .delayed: String(localized: "Bugünün sayısı biraz gecikti.")
        case .ready: String(localized: "Your cup is ready.")
        case .inProgress: String(localized: "Kaldığın yerden devam et.")
        case .completed: String(localized: "Bugünün sayısını bitirdin.")
        }
    }

    var detail: String {
        switch self {
        case .newDay: String(localized: "Açmak için dokun")
        case .delayed: String(localized: "Hazır olunca burada")
        case .ready(let snapshot): String(localized: "\(snapshot.estimatedMinutes) dk · \(snapshot.pageCount) bölüm")
        case .inProgress(let snapshot): String(localized: "\(min(snapshot.currentPage + 1, snapshot.pageCount))/\(snapshot.pageCount) bölüm")
        case .completed: String(localized: "Yarın yeni sayı")
        }
    }
}

#Preview(as: .systemMedium) {
    MorningCupWidget()
} timeline: {
    Entry(date: .now, snapshot: .preview)
    Entry(date: .now, snapshot: nil)
}
