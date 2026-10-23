import SwiftUI

// MARK: - Marka işareti

/// Pudra pembe güneşin önünde fincan, yanlarda adaçayı yaprakları ve bir parıltı.
struct CupMark: View {
    var size: CGFloat = 96

    var body: some View {
        ZStack {
            Circle()
                .fill(LinearGradient(colors: [Palette.powder, Palette.pink.opacity(0.7)], startPoint: .top, endPoint: .bottom))
                .frame(width: size * 0.52, height: size * 0.52)
                .offset(y: -size * 0.12)
            Image(systemName: "leaf.fill")
                .font(.system(size: size * 0.26))
                .foregroundStyle(Palette.sageDeep)
                .rotationEffect(.degrees(-60))
                .offset(x: -size * 0.26, y: size * 0.12)
            Image(systemName: "leaf.fill")
                .font(.system(size: size * 0.26))
                .foregroundStyle(Palette.sageDeep)
                .rotationEffect(.degrees(150))
                .scaleEffect(x: -1)
                .offset(x: size * 0.26, y: size * 0.12)
            Image(systemName: "cup.and.saucer.fill")
                .font(.system(size: size * 0.36))
                .foregroundStyle(Palette.rose)
                .offset(y: size * 0.1)
            Image(systemName: "sparkle")
                .font(.system(size: size * 0.16))
                .foregroundStyle(Palette.pink)
                .offset(x: size * 0.28, y: -size * 0.3)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// Uygulama ikonu biçiminde, yuvarlak köşeli zemin üzerinde marka işareti.
struct AppIconMark: View {
    var size: CGFloat = 88

    var body: some View {
        CupMark(size: size * 0.9)
            .frame(width: size, height: size)
            .background(
                RoundedRectangle(cornerRadius: size * 0.24, style: .continuous)
                    .fill(Palette.card)
                    .shadow(color: Palette.rose.opacity(0.12), radius: 12, y: 6)
            )
    }
}

// MARK: - Sabah sahnesi

/// Editoryal illüstrasyonlar gelene kadar kullanılan, paletle çizilmiş sakin bir sabah manzarası.
struct MorningScene: View {
    var showsCup = true

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            ZStack(alignment: .topLeading) {
                LinearGradient(colors: [Palette.cream, Palette.powder.opacity(0.55)], startPoint: .top, endPoint: .bottom)

                Circle()
                    .fill(LinearGradient(colors: [Palette.pink.opacity(0.55), Palette.powder], startPoint: .top, endPoint: .bottom))
                    .frame(width: size.width * 0.42)
                    .position(x: size.width * 0.6, y: size.height * 0.42)

                Hills(baseline: 0.58, amplitude: 0.08, phase: 0.3)
                    .fill(Palette.cream)
                Hills(baseline: 0.58, amplitude: 0.08, phase: 0.3)
                    .fill(Palette.sage.opacity(0.55))
                Hills(baseline: 0.68, amplitude: 0.03, phase: 1.4)
                    .fill(Palette.beige.opacity(0.9))
                Hills(baseline: 0.78, amplitude: 0.1, phase: 2.2)
                    .fill(Palette.sageDeep.opacity(0.7))

                flower(size: size.width * 0.09)
                    .position(x: size.width * 0.1, y: size.height * 0.84)
                flower(size: size.width * 0.06)
                    .position(x: size.width * 0.2, y: size.height * 0.92)
                flower(size: size.width * 0.07)
                    .position(x: size.width * 0.92, y: size.height * 0.9)

                if showsCup {
                    Image(systemName: "cup.and.saucer.fill")
                        .font(.system(size: size.width * 0.16))
                        .foregroundStyle(Palette.card)
                        .shadow(color: Palette.coffee.opacity(0.18), radius: 8, y: 4)
                        .position(x: size.width * 0.74, y: size.height * 0.84)
                }
            }
        }
        .clipped()
        .accessibilityHidden(true)
    }

    private func flower(size: CGFloat) -> some View {
        Image(systemName: "camera.macro")
            .font(.system(size: size))
            .foregroundStyle(Palette.pink)
    }
}

private struct Hills: Shape {
    let baseline: CGFloat
    let amplitude: CGFloat
    let phase: CGFloat

    nonisolated func path(in rect: CGRect) -> Path {
        var path = Path()
        let y0 = rect.height * baseline
        path.move(to: CGPoint(x: 0, y: rect.height))
        path.addLine(to: CGPoint(x: 0, y: y0))
        let steps = 48
        for step in 0...steps {
            let t = CGFloat(step) / CGFloat(steps)
            let wave = sin(t * .pi * 2 + phase) * 0.6 + sin(t * .pi * 5 + phase * 2) * 0.4
            path.addLine(to: CGPoint(x: rect.width * t, y: y0 - wave * rect.height * amplitude))
        }
        path.addLine(to: CGPoint(x: rect.width, y: rect.height))
        path.closeSubpath()
        return path
    }
}

// MARK: - Butonlar

/// Fincan gülü renginde, tam genişlikte hap biçimli ana eylem butonu.
struct PillButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.ui(17, weight: .medium, relativeTo: .headline))
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, minHeight: 54)
            .background(Capsule().fill(Palette.rose.opacity(isEnabled ? 1 : 0.4)))
            .opacity(configuration.isPressed ? 0.85 : 1)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

extension ButtonStyle where Self == PillButtonStyle {
    static var pill: PillButtonStyle { PillButtonStyle() }
}

/// "Sayıyı başlat →" biçiminde metin + ok.
struct ArrowLabel: View {
    let title: String

    var body: some View {
        HStack(spacing: 8) {
            Text(title)
            Image(systemName: "arrow.right")
                .font(.system(size: 15, weight: .medium))
        }
    }
}

// MARK: - İçerik parçaları

/// Küçük, büyük harfli bölüm etiketi: "ÖNEMLİ GELİŞME".
struct Kicker: View {
    let text: String
    var color: Color = Palette.rose
    /// Büyük harf dönüşümü için dil; İngilizce etiketlerde "i" → "İ" olmasın diye ayrı tutulur.
    var locale = Locale(identifier: "tr_TR")

    var body: some View {
        Text(text.uppercased(with: locale))
            .font(.ui(11, weight: .medium, relativeTo: .caption2))
            .tracking(1.2)
            .foregroundStyle(color)
    }
}

/// Okuyucuda başlık üstündeki yumuşak hap etiket.
struct KickerPill: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.ui(12, weight: .medium, relativeTo: .caption))
            .foregroundStyle(Palette.rose)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(Capsule().fill(Palette.powder.opacity(0.5)))
    }
}

/// Sayı içeriğindeki numaralı daire; okunduysa onay işaretine döner.
struct NumberBadge: View {
    let number: Int
    let color: Color
    var isDone = false

    var body: some View {
        ZStack {
            Circle().fill(color)
            if isDone {
                Image(systemName: "checkmark")
                    .font(.system(size: 11, weight: .bold))
            } else {
                Text("\(number)")
                    .font(.ui(12, weight: .semibold, relativeTo: .caption))
            }
        }
        .foregroundStyle(.white)
        .frame(width: 24, height: 24)
    }
}

extension IssuePage {
    var accentColor: Color {
        switch self {
        case .story(let story):
            switch story.kind {
            case .development: Palette.rose
            case .interest: Palette.sageDeep
            case .curiosity: Palette.sageDeep
            case .culture: Palette.rose
            }
        case .todayILearned: Palette.sageDeep
        case .question: Palette.rose
        }
    }

    var symbol: String {
        switch self {
        case .story(let story): story.kind.symbol
        case .todayILearned: "lightbulb"
        case .question: "questionmark.bubble"
        }
    }

    /// Tasarımdaki İngilizce marka etiketleri ("Today’s curiosity", "Today I learned").
    var kickerLocale: Locale {
        switch self {
        case .story(let story) where story.kind == .curiosity: Locale(identifier: "en_US")
        case .todayILearned: Locale(identifier: "en_US")
        default: Locale(identifier: "tr_TR")
        }
    }

    var imageName: String? {
        if case .story(let story) = self { return story.imageName }
        return nil
    }

    var remoteImage: StoryImage? {
        if case .story(let story) = self { return story.image }
        return nil
    }
}

/// Story görseli: sunucudaki fotoğraf, yoksa paketteki illüstrasyon, o da yoksa paletten bir degrade ve sembol.
/// Fotoğraf yüklenirken ya da bağlantı yokken yer tutucu görünür.
struct PageArtwork: View {
    let page: IssuePage
    var cornerRadius: CGFloat = 12
    var symbolScale: CGFloat = 0.36

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                if let remote = page.remoteImage {
                    AsyncImage(url: remote.url, transaction: Transaction(animation: .easeOut(duration: 0.2))) { phase in
                        if let image = phase.image {
                            image.resizable().scaledToFill()
                        } else {
                            placeholder(size: proxy.size)
                        }
                    }
                } else if let imageName = page.imageName {
                    Image(imageName)
                        .resizable()
                        .scaledToFill()
                } else {
                    placeholder(size: proxy.size)
                }
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        .accessibilityHidden(true)
    }

    private func placeholder(size: CGSize) -> some View {
        ZStack {
            LinearGradient(
                colors: [Palette.powder.opacity(0.8), page.accentColor.opacity(0.55)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            Image(systemName: page.symbol)
                .font(.system(size: min(size.width, size.height) * symbolScale, weight: .light))
                .foregroundStyle(.white.opacity(0.9))
        }
    }
}

/// Fotoğrafın hak sahibi ve lisansı; lisanslar atfın görünür olmasını ister.
struct ImageCredit: View {
    let image: StoryImage

    var body: some View {
        Group {
            if let source = image.sourceUrl {
                Link(destination: source) { label }
            } else {
                label
            }
        }
        .font(.caption2)
        .foregroundStyle(Palette.coffeeSecondary)
    }

    private var label: some View {
        Text("Fotoğraf: \(image.attribution)")
            .lineLimit(2)
            .multilineTextAlignment(.leading)
    }
}

// MARK: - Yerleşim

/// Chip'leri satıra sığdığı kadar dizen basit akış yerleşimi.
struct FlowLayout: Layout {
    var spacing: CGFloat = 10
    var lineSpacing: CGFloat = 12

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = arrange(subviews: subviews, maxWidth: proposal.width ?? .infinity)
        let height = rows.reduce(0) { $0 + $1.height } + lineSpacing * CGFloat(max(rows.count - 1, 0))
        let width = rows.map(\.width).max() ?? 0
        return CGSize(width: proposal.width ?? width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for row in arrange(subviews: subviews, maxWidth: bounds.width) {
            var x = bounds.minX
            for index in row.indices {
                let size = subviews[index].sizeThatFits(.unspecified)
                subviews[index].place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
                x += size.width + spacing
            }
            y += row.height + lineSpacing
        }
    }

    private struct Row {
        var indices: [Int] = []
        var width: CGFloat = 0
        var height: CGFloat = 0
    }

    private func arrange(subviews: Subviews, maxWidth: CGFloat) -> [Row] {
        var rows: [Row] = [Row()]
        for index in subviews.indices {
            let size = subviews[index].sizeThatFits(.unspecified)
            let extra = rows[rows.count - 1].indices.isEmpty ? size.width : size.width + spacing
            if rows[rows.count - 1].width + extra > maxWidth, !rows[rows.count - 1].indices.isEmpty {
                rows.append(Row())
            }
            let isFirst = rows[rows.count - 1].indices.isEmpty
            rows[rows.count - 1].indices.append(index)
            rows[rows.count - 1].width += isFirst ? size.width : size.width + spacing
            rows[rows.count - 1].height = max(rows[rows.count - 1].height, size.height)
        }
        return rows
    }
}
