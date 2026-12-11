import SwiftUI

/// "Bu yazı neden karşımda?": seçimin gerekçeleri, okurun kendi tercihleri ve davranışıyla.
struct WhyThisStoryView: View {
    let story: Story
    let reasons: SelectionReasons

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 28) {
                    QuestionHeader(
                        question: String(localized: "Bu yazı neden karşımda?"),
                        reason: story.title
                    )

                    VStack(alignment: .leading, spacing: 16) {
                        ForEach(reasons.explanation, id: \.self) { line in
                            HStack(alignment: .firstTextBaseline, spacing: 12) {
                                Circle()
                                    .fill(Palette.rose)
                                    .frame(width: 7, height: 7)
                                    .alignmentGuide(.firstTextBaseline) { $0[.bottom] - 1 }
                                    .accessibilityHidden(true)
                                Text(line)
                                    .font(.ui(17, relativeTo: .body))
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                    .padding(22)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Palette.beige))

                    Text("Yanlış mı tahmin ettik? Yazının altındaki \"Daha az\" ile benzerlerini geri çekebilir, Profil'den ilgi alanlarını değiştirebilirsin.")
                        .font(.ui(15, relativeTo: .subheadline))
                        .foregroundStyle(Palette.coffeeSecondary)
                        .fixedSize(horizontal: false, vertical: true)

                    NavigationLink {
                        HowWeChooseView()
                    } label: {
                        HStack(spacing: 6) {
                            Text("Seçkini nasıl yapıyoruz?")
                            Image(systemName: "arrow.forward")
                        }
                        .font(.ui(15, weight: .medium, relativeTo: .subheadline))
                        .foregroundStyle(Palette.rose)
                        .frame(minHeight: 44)
                    }
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 24)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .background(Palette.cream.ignoresSafeArea())
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Kapat") { dismiss() }
                }
            }
        }
        .font(.ui(17))
        .lineSpacing(Theme.lineSpacing)
        .foregroundStyle(Palette.coffee)
        .tint(Palette.rose)
        .presentationDetents([.medium, .large])
    }
}

extension SelectionReasons {
    /// Okura gösterilen cümleler; kişisel gerekçeler önce, yerin kendi kuralı sonra.
    var explanation: [String] {
        var lines: [String] = []
        let interestTitles = Self.titles(interests)
        let adjacentTitles = Self.titles(adjacent)
        let motivationTitle = motivation.flatMap(ReadingMotivation.init(rawValue:))?.title

        if !interestTitles.isEmpty {
            lines.append(isColdStart
                ? String(localized: "Henüz ilgi alanı seçmedin; okuma amacına uyan konulardan: \(Self.list(interestTitles)).")
                : String(localized: "Seçtiğin ilgi alanlarından: \(Self.list(interestTitles))."))
        } else if !adjacentTitles.isEmpty {
            lines.append(String(localized: "Seçtiğin konulara komşu bir alandan: \(Self.list(adjacentTitles)). Seni yalnızca bildiğin konulara kapatmamak için."))
        }
        if let customInterest {
            lines.append(String(localized: "Kendi eklediğin ilgi alanı için seçildi: \"\(customInterest)\"."))
        }
        if let motivationTitle {
            lines.append(String(localized: "Okuma amacına uyuyor: \"\(motivationTitle)\"."))
        }
        if followsNews {
            lines.append(String(localized: "Gündemde her şeyden haberdar olmak istediğini söyledin."))
        }
        let learnedTitles = Self.titles(learned)
        if !learnedTitles.isEmpty {
            lines.append(String(localized: "Son zamanlarda bu konulardaki yazılara daha çok zaman ayırdın ya da \"Daha fazla\" dedin: \(Self.list(learnedTitles))."))
        }
        let highlightedTitles = Self.titles(highlighted)
        if !highlightedTitles.isEmpty {
            lines.append(String(localized: "Bu konulardaki yazılarda cümle vurguladın: \(Self.list(highlightedTitles))."))
        }
        let learnedAdjacentTitles = Self.titles(learnedAdjacent)
        if !learnedAdjacentTitles.isEmpty {
            lines.append(String(localized: "Son zamanlarda ilgi gösterdiğin konulara yakın bir alandan. İlgi gösterdiklerin: \(Self.list(learnedAdjacentTitles))."))
        }
        if isDiscovery {
            lines.append(String(localized: "Seni biraz şaşırtmak için: alışık olduğun konuların dışından seçildi."))
        }
        if discoveryEarned {
            lines.append(String(localized: "Alışık olduğun konuların dışındaki yazıları sonuna kadar okuyorsun; keşfe biraz daha yer açtık."))
        }
        let novelTitles = Self.titles(novel)
        if !novelTitles.isEmpty {
            lines.append(String(localized: "Son bir ayda sana hiç göstermediğimiz bir konu: \(Self.list(novelTitles))."))
        }

        switch kind {
        case .development:
            lines.append(isDayBound
                ? String(localized: "Her sayıda iki önemli gelişme var; bu, bugüne ait gelişmelerden biri.")
                : String(localized: "Her sayıda iki önemli gelişme var; bu, güncelliğini koruyan bir gelişme."))
        case .interest where seriesID != nil:
            lines.append(String(localized: "Başladığın mini serinin bugünkü bölümü. Seri sürdükçe “Sana göre” yerine her sabah sıradaki bölüm gelir."))
        case .interest:
            lines.append(String(localized: "\"Sana göre\" yeri her gün ilgi alanlarından seçilir."))
        case .curiosity:
            lines.append(String(localized: "Merak yeri gündemin dışından, bilmediğin bir şeyi öğretmek için."))
        case .culture:
            lines.append(String(localized: "Her sayıda bir kültür molası var: kültür, tarih, sanat, kitaplar, yeme içme ya da seyahat."))
        }
        if !isPersonal {
            lines.append(String(localized: "Bugünün havuzunda bu yere senin için en uygun aday buydu."))
        }
        return lines
    }

    private static func titles(_ raw: [String]) -> [String] {
        raw.compactMap { Interest(rawValue: $0)?.title }
    }

    /// Uygulamanın dilinde liste: "A", "A ve B", "A, B ve C" / "A, B, and C".
    static func list(_ items: [String]) -> String {
        items.formatted(.list(type: .and).locale(AppLocale.current))
    }
}
