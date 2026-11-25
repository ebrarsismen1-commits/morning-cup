import SwiftUI

// MARK: - Marka işareti

/// Uygulama ikonundaki işaret (`docs/brand/mark.svg`): güneşin önünde iki adaçayı yaprağı,
/// iki yapraktan oluşan kulplu fincan ve bir parıltı. Parçalar arasındaki ince boşluklar
/// zemin rengine boyanmak yerine oyulur; işaret her zeminde ve koyu modda aynı görünür.
struct CupMark: View {
    var size: CGFloat = 96

    private static let sun = Color(red: 0xEC / 255, green: 0xB3 / 255, blue: 0xB5 / 255)
    private static let leaf = Color(red: 0xC9 / 255, green: 0xCB / 255, blue: 0xA5 / 255)
    private static let cup = Color(red: 0xD3 / 255, green: 0x90 / 255, blue: 0x8E / 255)
    private static let sparkle = Color(red: 0xE0 / 255, green: 0x7A / 255, blue: 0x97 / 255)

    var body: some View {
        let gap = MarkShape.scale(for: size) * 16
        ZStack {
            MarkShape(part: .sun).fill(Self.sun)
            MarkShape(part: .sparkle).fill(Self.sparkle)
            ForEach([MarkShape.Part.leftLeaf, .rightLeaf, .leftPetal, .rightPetal], id: \.self) { part in
                MarkShape(part: part)
                    .stroke(style: StrokeStyle(lineWidth: gap, lineJoin: .round))
                    .blendMode(.destinationOut)
                MarkShape(part: part).fill(part.isLeaf ? Self.leaf : Self.cup)
            }
            MarkShape(part: .handle)
                .stroke(Self.cup, style: StrokeStyle(lineWidth: MarkShape.scale(for: size) * 34, lineCap: .round))
        }
        .compositingGroup()
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// İşaretin parçaları; koordinatlar `mark.svg` ile aynıdır ve kare bir çerçeveye ölçeklenir.
private nonisolated struct MarkShape: Shape {
    enum Part: Hashable {
        case sun, sparkle, leftLeaf, rightLeaf, leftPetal, rightPetal, handle

        var isLeaf: Bool { self == .leftLeaf || self == .rightLeaf }
    }

    let part: Part

    /// SVG'de işaretin kapladığı kare: x 130…950, y 110…930.
    private static let origin = CGPoint(x: 130, y: 110)
    private static let side: CGFloat = 820

    static func scale(for size: CGFloat) -> CGFloat { size / side }

    func path(in rect: CGRect) -> Path {
        let scale = min(rect.width, rect.height) / Self.side
        let mirrored = part == .rightLeaf || part == .rightPetal
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: rect.minX + ((mirrored ? 1000 - x : x) - Self.origin.x) * scale,
                    y: rect.minY + (y - Self.origin.y) * scale)
        }

        var path = Path()
        switch part {
        case .sun:
            let r = 182 * scale
            path.addEllipse(in: CGRect(x: p(500, 478).x - r, y: p(500, 478).y - r, width: r * 2, height: r * 2))
        case .sparkle:
            path.move(to: p(752, 196))
            path.addCurve(to: p(846, 292), control1: p(760, 260), control2: p(776, 278))
            path.addCurve(to: p(752, 388), control1: p(776, 306), control2: p(760, 324))
            path.addCurve(to: p(658, 292), control1: p(744, 324), control2: p(728, 306))
            path.addCurve(to: p(752, 196), control1: p(728, 278), control2: p(744, 260))
            path.closeSubpath()
        case .leftLeaf, .rightLeaf:
            path.move(to: p(206, 404))
            path.addCurve(to: p(500, 724), control1: p(320, 430), control2: p(470, 530))
            path.addCurve(to: p(264, 528), control1: p(420, 686), control2: p(300, 610))
            path.addCurve(to: p(206, 404), control1: p(246, 486), control2: p(226, 440))
            path.closeSubpath()
        case .leftPetal, .rightPetal:
            path.move(to: p(144, 484))
            path.addCurve(to: p(500, 752), control1: p(300, 508), control2: p(452, 598))
            path.addLine(to: p(500, 848))
            path.addCurve(to: p(206, 664), control1: p(420, 826), control2: p(270, 778))
            path.addCurve(to: p(144, 484), control1: p(172, 604), control2: p(150, 548))
            path.closeSubpath()
        case .handle:
            path.move(to: p(806, 530))
            path.addCurve(to: p(922, 566), control1: p(886, 466), control2: p(942, 496))
            path.addCurve(to: p(730, 698), control1: p(904, 628), control2: p(840, 668))
        }
        return path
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

// MARK: - Alt şerit

extension View {
    /// Kaydırılan içeriğin altına sabitlenen şeridin zemini. Üst kenarı yumuşakça kaybolur ki
    /// altına giren kart kesilmiş değil, devam ediyormuş gibi görünsün; zemin yan güvenli alanlara da
    /// uzanır (iPhone Duo'da kamera sütunu).
    func bottomBarBackground(_ color: Color) -> some View {
        background(alignment: .top) {
            ZStack(alignment: .top) {
                color.ignoresSafeArea(edges: [.horizontal, .bottom])
                LinearGradient(colors: [color.opacity(0), color], startPoint: .top, endPoint: .bottom)
                    .frame(height: 24)
                    .offset(y: -24)
                    .ignoresSafeArea(edges: .horizontal)
                    .allowsHitTesting(false)
            }
        }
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
            Image(systemName: "arrow.forward")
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
