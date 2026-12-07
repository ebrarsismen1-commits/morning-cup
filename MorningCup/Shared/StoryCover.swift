import SwiftUI
import UIKit

// MARK: - Konu görünümü

extension Interest {
    /// Kapakta konunun yerine duran SF Symbol. Yön taşıyan simgeler (ok, uçak) bilinçli olarak
    /// seçilmedi; Arapçada (RTL) ters dönmeleri gerekmez.
    var symbol: String {
        switch self {
        case .world: "globe.europe.africa"
        case .economy: "chart.line.uptrend.xyaxis"
        case .business: "briefcase"
        case .technology: "cpu"
        case .ai: "sparkles"
        case .science: "atom"
        case .space: "moon.stars"
        case .nature: "leaf"
        case .environment: "cloud.sun"
        case .health: "heart"
        case .psychology: "brain.head.profile"
        case .lifestyle: "cup.and.saucer"
        case .food: "fork.knife"
        case .travel: "map"
        case .sports: "trophy"
        case .philosophy: "lightbulb"
        case .culture: "theatermasks"
        case .history: "building.columns"
        case .arts: "paintpalette"
        case .books: "book"
        case .music: "music.note"
        case .film: "film"
        }
    }

    /// Ailedeki sırası; aynı ailenin konuları geçişin yönüyle birbirinden ayrılır.
    fileprivate var orderInFamily: Int {
        family.interests.firstIndex(of: self) ?? 0
    }
}

extension InterestFamily {
    /// Kapak geçişinin iki ucu ve simge rengi. Tonlar paletten türetildi: sıcak krem zemin üzerinde
    /// sakin, düşük doygunlukta; koyu modda aynı tonların koyu karşılıkları.
    fileprivate var cover: (start: Color, end: Color, ink: Color) {
        switch self {
        case .currentAffairs: // fincan gülü
            (Self.dynamic(0xF4DCD9, 0x3A2A2A), Self.dynamic(0xD9A3A0, 0x5C3B3B), Self.dynamic(0xFFFBF8, 0xF0C9C6))
        case .techAndScience: // sabah mavisi
            (Self.dynamic(0xDCE3EA, 0x252C35), Self.dynamic(0xA9B9CA, 0x3B4858), Self.dynamic(0xFBFCFD, 0xC9D6E4))
        case .natureAndBody: // adaçayı
            (Self.dynamic(0xE3E6D6, 0x2A2D24), Self.dynamic(0xA9B092, 0x48503D), Self.dynamic(0xFCFDF8, 0xD5DBC0))
        case .mindAndLife: // kayısı
            (Self.dynamic(0xF6E3D3, 0x3A2D24), Self.dynamic(0xE0B48F, 0x5E4433), Self.dynamic(0xFFFBF7, 0xF0D2B9))
        case .culture: // erik
            (Self.dynamic(0xE9DEEA, 0x30283A), Self.dynamic(0xBFA6C4, 0x4E3F55), Self.dynamic(0xFDFBFD, 0xE0CDE5))
        }
    }

    private static func dynamic(_ light: UInt32, _ dark: UInt32) -> Color {
        func color(_ hex: UInt32) -> UIColor {
            UIColor(red: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
                    blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
        }
        return Color(UIColor { $0.userInterfaceStyle == .dark ? color(dark) : color(light) })
    }
}

// MARK: - Kapak

/// Story kartının ve okuma sayfasının üst görseli. Editör bir görsel eklediyse o gösterilir;
/// yoksa, yüklenirken ya da yüklenemezse konunun renk geçişi ve simgesi durur. Kartlar her zaman
/// bir kapakla açılır; okuma ve derin okuma sayfaları kapağı yalnızca görsel varsa gösterir.
struct StoryCover: View {
    let story: Story
    var height: CGFloat = 200
    var cornerRadius: CGFloat = 18
    /// Okuma sayfasında görsel kadrajda çok yavaş kayar; listelerde durur.
    var drifts = false

    var body: some View {
        Group {
            if let imageName = story.imageName {
                CoverPhoto(image: Image(imageName), drifts: drifts)
            } else if let url = story.coverImageURL {
                AsyncImage(url: url, transaction: Transaction(animation: .easeOut(duration: 0.3))) { phase in
                    if case .success(let image) = phase {
                        CoverPhoto(image: image, drifts: drifts)
                            .transition(.opacity)
                    } else {
                        // Yüklenirken ve yüklenemezse: konunun renk geçişi.
                        artwork
                    }
                }
            } else {
                artwork
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: height)
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        .accessibilityHidden(true)
    }

    private var artwork: some View {
        TopicArtwork(interest: story.primaryInterest, kind: story.kind, height: height)
    }
}

private struct CoverPhoto: View {
    let image: Image
    let drifts: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isDrifting = false

    var body: some View {
        image
            .resizable()
            .scaledToFill()
            .scaleEffect(isDrifting ? 1.08 : 1, anchor: .center)
            .frame(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity)
            .clipped()
            .onAppear {
                guard drifts, !reduceMotion else { return }
                withAnimation(.easeInOut(duration: 18).repeatForever(autoreverses: true)) { isDrifting = true }
            }
    }
}

/// Konunun renk geçişi, yumuşak bir ışık halkası ve kenara yaslanmış büyük simge.
private struct TopicArtwork: View {
    let interest: Interest?
    let kind: StoryKind
    let height: CGFloat

    var body: some View {
        let family = interest?.family ?? kind.fallbackFamily
        let colors = family.cover
        // Ailedeki sıraya göre geçişin yönü döner; aynı aileden iki kart yan yana tıpatıp görünmez.
        let turn = Double(interest?.orderInFamily ?? 0) * 0.18
        let start = UnitPoint(x: 0.1 + turn, y: 0)
        let end = UnitPoint(x: 0.9 - turn, y: 1)

        ZStack {
            LinearGradient(colors: [colors.start, colors.end], startPoint: start, endPoint: end)
            RadialGradient(
                colors: [colors.ink.opacity(0.35), colors.ink.opacity(0)],
                center: UnitPoint(x: 0.22, y: 0.18), startRadius: 0, endRadius: height * 0.9
            )
            // Simge süstür, metin değil: kapak yüksekliğiyle orantılı, Metin Boyutu'ndan bağımsız.
            Image(systemName: interest?.symbol ?? "cup.and.saucer")
                .font(.system(size: height * 0.46, weight: .light))
                .foregroundStyle(colors.ink.opacity(0.9))
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                .padding(.trailing, height * 0.14)
                .padding(.bottom, height * 0.12)
        }
    }
}

private extension StoryKind {
    /// Etiketi tanınmayan story için renk ailesi.
    var fallbackFamily: InterestFamily {
        switch self {
        case .development: .currentAffairs
        case .interest: .mindAndLife
        case .curiosity: .natureAndBody
        case .culture: .culture
        }
    }
}

#Preview("Kapaklar") {
    ScrollView {
        VStack(spacing: 12) {
            ForEach(Interest.allCases) { interest in
                StoryCover(story: Story(
                    id: interest.rawValue, kind: .interest, title: interest.title, whatHappened: "", context: "",
                    whyItMatters: "", keyIdea: "", sources: [], tags: [interest.rawValue], readingSeconds: 60,
                    imageName: nil, deepDive: nil
                ), height: 120)
            }
        }
        .padding()
    }
}
