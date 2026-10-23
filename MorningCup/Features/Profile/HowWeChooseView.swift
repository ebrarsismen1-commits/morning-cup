import SwiftUI

/// Seçim algoritmasının okura açık anlatımı: hangi sinyaller, senin değerlerinle.
struct HowWeChooseView: View {
    @Environment(AppModel.self) private var model
    @State private var isConfirmingReset = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 36) {
                QuestionHeader(
                    question: "Seçkini nasıl yapıyoruz?",
                    reason: "Her sabah editörlerin onayladığı ortak bir havuz var. Herkes aynı havuzdan okur; senin sayına hangi yazıların gireceğini tercihlerin belirler."
                )

                mixCard

                Step(
                    heading: "Önce süzüyoruz",
                    text: "Yalnızca editör onaylı, kaynağı belli ve bugüne ait ya da zamansız yazılar aday olur. Daha önce okuduğun yazılar geri gelmez."
                )

                VStack(alignment: .leading, spacing: 12) {
                    SectionHeading("Sonra puanlıyoruz")
                    Text("Her aday senin için puanlanır. Puanı şunlar belirler:")
                        .font(.ui(17, relativeTo: .body))
                    VStack(alignment: .leading, spacing: 14) {
                        Signal(title: "İlgi alanların", value: interestsValue)
                        Signal(title: "Komşu konular", value: neighboursValue)
                        Signal(title: "Okuma amacın", value: model.preferences.motivation?.title ?? "Seçilmedi")
                        Signal(title: "Gündem tonu", value: model.preferences.newsAppetite.detail)
                        Signal(title: "Okurken yaptıkların", value: feedbackValue)
                        Signal(title: "Kaydettiklerin", value: savedValue)
                        Signal(title: "Tazelik", value: "Bugüne ait yazılar zamansız olanların önüne geçer.")
                    }
                    .padding(.top, 4)
                }

                Step(
                    heading: "Sonra çeşitlendiriyoruz",
                    text: "Aynı konu bir sayıda iki kez gelmez; aynı aileden konular da seyreltilir. Son üç günde sık gördüğün konular bugün biraz geri çekilir. Böylece sayın tek bir konuya kapanmaz."
                )

                Step(
                    heading: "Ve sayıyı kapatıyoruz",
                    text: "İki önemli gelişme, sana göre bir konu, bir merak, bir kültür molası, Today I Learned ve günün sorusu. Bitirdiğinde gerçekten bitiyor."
                )

                feedbackCard
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 16)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(Palette.cream.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog(
            "Öğrendiklerimiz sıfırlansın mı?",
            isPresented: $isConfirmingReset,
            titleVisibility: .visible
        ) {
            Button("Sıfırla", role: .destructive) {
                model.feedback.reset()
                model.interestSignals.reset()
            }
            Button("Vazgeç", role: .cancel) {}
        } message: {
            Text("\"Daha fazla\" ve \"daha az\" işaretlerin ve okuma davranışından öğrendiklerimiz silinir. Kayıtların kalır. Seçim yarından itibaren profiline göre yeniden öğrenir.")
        }
    }

    // MARK: - Karışım

    private var mixCard: some View {
        let mix = model.preferences.surprise.mix
        return VStack(alignment: .leading, spacing: 16) {
            Text(model.preferences.surprise.title)
                .font(.display(26, relativeTo: .title3))
                .lineSpacing(0)
            GeometryReader { proxy in
                HStack(spacing: 4) {
                    Capsule().fill(Palette.rose)
                        .frame(width: segmentWidth(mix.core, in: proxy.size.width))
                    Capsule().fill(Palette.sageDeep)
                        .frame(width: segmentWidth(mix.adjacent, in: proxy.size.width))
                    Capsule().fill(Palette.coffeeSecondary)
                        .frame(width: segmentWidth(mix.discovery, in: proxy.size.width))
                }
            }
            .frame(height: 10)
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 6) {
                MixLegend(color: Palette.rose, text: "Yaklaşık %\(mix.core) ilgi alanların")
                MixLegend(color: Palette.sageDeep, text: "%\(mix.adjacent) komşu konular")
                MixLegend(color: Palette.coffeeSecondary, text: "%\(mix.discovery) keşif: hiç seçmediğin bir alandan")
            }
        }
        .padding(22)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Palette.card))
    }

    private func segmentWidth(_ percent: Int, in width: CGFloat) -> CGFloat {
        max((width - 8) * CGFloat(percent) / 100, 4)
    }

    // MARK: - Değerler

    private var interestsValue: String {
        let titles = Interest.allCases.filter(model.preferences.interests.contains).map(\.title)
        return titles.isEmpty ? "Seçilmedi; seçki gündeme ve tazeliğe göre yapılır." : titles.joined(separator: ", ")
    }

    private var neighboursValue: String {
        let families = Set(model.preferences.interests.map(\.family))
        let neighbours = Interest.allCases.filter { families.contains($0.family) && !model.preferences.interests.contains($0) }
        guard !neighbours.isEmpty else { return "İlgi alanlarını seçtiğinde onlara yakın konular da arada gelir." }
        return neighbours.map(\.title).joined(separator: ", ")
    }

    private var feedbackValue: String {
        let more = model.feedback.moreCount
        let less = model.feedback.lessCount
        let signals = model.interestSignals.signals.count
        guard more + less + signals > 0 else {
            return "\"Daha fazla\" ya da \"daha az\" dediğin, sonuna kadar okuduğun ya da hızla geçtiğin konular öne çıkar ya da geri çekilir. Eski sinyaller üç haftada yarıya iner."
        }
        return "\(more) kez daha fazla, \(less) kez daha az dedin; \(signals) okuma sinyali var. Eski sinyaller üç haftada yarıya iner."
    }

    private var savedValue: String {
        let count = model.saved.items.count
        return count == 0 ? "Kaydettiğin yazıların konuları hafifçe öne çıkar." : "\(count) kayıt; konuları hafifçe öne çıkar."
    }

    @ViewBuilder
    private var feedbackCard: some View {
        if model.feedback.moreCount + model.feedback.lessCount + model.interestSignals.signals.count > 0 {
            Button("Öğrendiklerimizi sıfırla") { isConfirmingReset = true }
                .font(.ui(15, relativeTo: .subheadline))
                .foregroundStyle(Palette.rose)
                .underline()
                .frame(maxWidth: .infinity, minHeight: 44)
        }
    }
}

private struct Step: View {
    let heading: String
    let text: String

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeading(heading)
            Text(text)
                .font(.ui(17, relativeTo: .body))
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

private struct Signal: View {
    let title: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.ui(15, weight: .semibold, relativeTo: .subheadline))
            Text(value)
                .font(.ui(15, relativeTo: .subheadline))
                .foregroundStyle(Palette.coffeeSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }
}

private struct MixLegend: View {
    let color: Color
    let text: String

    var body: some View {
        HStack(spacing: 10) {
            Circle().fill(color).frame(width: 10, height: 10)
            Text(text)
                .font(.ui(15, relativeTo: .subheadline))
        }
    }
}
