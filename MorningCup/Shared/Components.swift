import SwiftUI

// MARK: - Marka işareti

/// Pudra pembe güneşin önünde fincan, yanlarda adaçayı yaprakları ve bir parıltı.
struct CupMark: View {
    var size: CGFloat = 96

    var body: some View {
        ZStack {
            Circle()
                .fill(Palette.powder)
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

// MARK: - Sabah sahnesi

/// Paletin düz renkleriyle çizilmiş sabah manzarası. Güneş, günün o anki saatine göre yükselir:
/// sabah erken açan alçakta, öğlen açan tepede görür. Sahne göründüğünde güneş tepelerin ardından doğar.
struct MorningScene: View {
    var showsCup = true
    var date: Date = .now

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hasRisen = false

    /// 0 ufukta, 1 tepede. 06.00'da doğar, 12.00'de tepede, 18.00'de batar; gece ufkun hemen üstünde kalır.
    static func elevation(at date: Date, calendar: Calendar = .current) -> Double {
        let parts = calendar.dateComponents([.hour, .minute], from: date)
        let hour = Double(parts.hour ?? 0) + Double(parts.minute ?? 0) / 60
        guard (6...18).contains(hour) else { return 0.12 }
        return max(0.12, sin(.pi * (hour - 6) / 12))
    }

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            ZStack(alignment: .topLeading) {
                Palette.cream

                // Güneş çerçeveye sığar; tepesi kesik bir daire yarım kalmış görünür.
                let sun = min(size.width * 0.42, size.height * 0.72)
                let highest = size.height * 0.08 + sun / 2
                let lowest = size.height * 0.58 + sun * 0.1
                let resting = lowest - (lowest - highest) * Self.elevation(at: date)
                Circle()
                    .fill(Palette.powder)
                    .frame(width: sun, height: sun)
                    .position(x: size.width * 0.6, y: hasRisen || reduceMotion ? resting : lowest + sun)

                Hills(baseline: 0.58, amplitude: 0.08, phase: 0.3)
                    .fill(Palette.sage)
                Hills(baseline: 0.68, amplitude: 0.03, phase: 1.4)
                    .fill(Palette.beige)
                Hills(baseline: 0.78, amplitude: 0.1, phase: 2.2)
                    .fill(Palette.sageDeep)

                if showsCup {
                    Image(systemName: "cup.and.saucer.fill")
                        .font(.system(size: size.width * 0.16))
                        .foregroundStyle(Palette.card)
                        .position(x: size.width * 0.74, y: size.height * 0.84)
                }
            }
        }
        .clipped()
        .accessibilityHidden(true)
        .onAppear {
            guard !hasRisen else { return }
            withAnimation(.easeOut(duration: 1.6).delay(0.2)) { hasRisen = true }
        }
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

/// Kart biçimli dokunulabilir alanlar için basılma geri bildirimi.
struct PressableButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .opacity(configuration.isPressed ? 0.88 : 1)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

extension ButtonStyle where Self == PressableButtonStyle {
    static var pressable: PressableButtonStyle { PressableButtonStyle() }
}

// MARK: - Hareket

/// Bölüm parçalarının sırayla girişi: başlık, metin, görsel 75 ms arayla, 24 pt aşağıdan belirerek.
/// Hareketi azalt açıkken yalnızca belirir. İçerik hiçbir durumda gizli kalmaz; görünür olunca başlar.
private struct Entrance: ViewModifier {
    let order: Int

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isVisible = false

    func body(content: Content) -> some View {
        content
            .opacity(isVisible ? 1 : 0)
            .offset(y: isVisible || reduceMotion ? 0 : 24)
            .onAppear {
                withAnimation(.easeOut(duration: 0.45).delay(Double(order) * 0.075)) { isVisible = true }
            }
    }
}

extension View {
    func entrance(_ order: Int) -> some View {
        modifier(Entrance(order: order))
    }
}

// MARK: - İçerik parçaları

/// Bir bölümün başlığı: gövde metniyle aynı boyda, yalnızca ağırlıkla ayrılır.
struct SectionHeading: View {
    let text: String

    init(_ text: String) {
        self.text = text
    }

    var body: some View {
        Text(text)
            .font(.ui(17, weight: .semibold, relativeTo: .headline))
            .foregroundStyle(Palette.coffee)
            .accessibilityAddTraits(.isHeader)
    }
}

/// Başlığın altındaki tek satırlık künye: tür ve okuma süresi.
struct MetaLine: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.ui(15, relativeTo: .subheadline))
            .foregroundStyle(Palette.coffeeSecondary)
    }
}

/// Sayfanın büyük başlığı. İki satıra sığıyorsa tam boyda, sığmıyorsa daha küçük boyda dizilir;
/// başlık hiçbir zaman kesilmez.
struct DisplayTitle: View {
    let text: String
    var size: CGFloat = 40
    var fallbackSize: CGFloat = 32

    var body: some View {
        TwoLineFit {
            // Ölçü: aynı fontta iki satırın yüksekliği. Görünmez.
            Text("A\nA")
                .font(.display(size, relativeTo: .largeTitle))
                .hidden()
            Text(text)
                .font(.display(size, relativeTo: .largeTitle))
            Text(text)
                .font(.display(fallbackSize, relativeTo: .largeTitle))
        }
        // Başlıklar fontun kendi satır aralığıyla dizilir; geniş satır arası yalnızca paragraflar için.
        .lineSpacing(0)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(text)
        .accessibilityAddTraits(.isHeader)
    }
}

/// Üç alt görünüm alır: iki satırlık ölçü, büyük başlık, küçük başlık. Büyük başlık verilen genişlikte
/// ölçüden yüksek değilse onu, değilse küçüğünü yerleştirir. Seçilmeyenler ekran dışına konur.
private struct TwoLineFit: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = ProposedViewSize(width: proposal.width, height: nil)
        let size = subviews[chosenIndex(subviews, width: width)].sizeThatFits(width)
        return CGSize(width: proposal.width ?? size.width, height: size.height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let width = ProposedViewSize(width: bounds.width, height: nil)
        let chosen = chosenIndex(subviews, width: width)
        for index in subviews.indices {
            let origin = index == chosen ? bounds.origin : CGPoint(x: -10_000, y: -10_000)
            subviews[index].place(at: origin, proposal: width)
        }
    }

    private func chosenIndex(_ subviews: Subviews, width: ProposedViewSize) -> Int {
        let twoLines = subviews[0].sizeThatFits(width).height
        return subviews[1].sizeThatFits(width).height <= twoLines + 1 ? 1 : 2
    }
}

extension IssuePage {
    /// Bölümün türünü taşıyan veri rengi; listede tür adında kullanılır.
    var accentColor: Color {
        switch self {
        case .story(let story):
            switch story.kind {
            case .development, .culture: Palette.rose
            case .interest, .curiosity: Palette.sageDeep
            }
        case .todayILearned: Palette.sageDeep
        case .question: Palette.rose
        }
    }

    /// Sayfanın başlığını taşıyan düz renk alanı.
    var fieldColor: Color {
        switch self {
        case .story(let story):
            switch story.kind {
            case .development, .culture: Palette.powder
            case .interest, .curiosity: Palette.sage
            }
        case .todayILearned: Palette.sage
        case .question: Palette.powder
        }
    }
}

extension IssuePage {
    var imageName: String? {
        if case .story(let story) = self { return story.imageName }
        return nil
    }
}

/// Story'nin editoryal görseli; kadrajda çok yavaş kayar. Görseli olmayan story için hiçbir şey çizmez:
/// yer tutucu bir sembol, boş bir kutudan daha kötüdür.
struct StoryImage: View {
    let story: Story
    var height: CGFloat = 240

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isDrifting = false

    var body: some View {
        if let imageName = story.imageName {
            Image(imageName)
                .resizable()
                .scaledToFill()
                .scaleEffect(isDrifting ? 1.08 : 1, anchor: .center)
                .frame(maxWidth: .infinity)
                .frame(height: height)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .accessibilityHidden(true)
                .onAppear {
                    guard !reduceMotion else { return }
                    withAnimation(.easeInOut(duration: 18).repeatForever(autoreverses: true)) { isDrifting = true }
                }
        }
    }
}

/// Listelerde story görselinin kare kesiti.
struct StoryThumbnail: View {
    let imageName: String

    var body: some View {
        Image(imageName)
            .resizable()
            .scaledToFill()
            .frame(width: 76, height: 76)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .accessibilityHidden(true)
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
