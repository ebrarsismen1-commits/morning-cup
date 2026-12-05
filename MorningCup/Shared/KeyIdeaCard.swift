import CoreTransferable
import SwiftUI
import UniformTypeIdentifiers

/// Paylaşım kartı: yazının "Akılda kalsın" cümlesi, başlığı ve Morning Cup imzası. Ekranda
/// gösterilmez; paylaşılırken görsele çevrilir. Her cihazda ve temada aynı çıksın diye boyutu,
/// açık teması ve metin boyutu sabittir.
struct KeyIdeaCard: View {
    let story: Story

    /// Nokta cinsinden; üç kat ölçekle 1080 × 1350 piksel (4:5) görsel verir.
    static let size = CGSize(width: 360, height: 450)
    static let scale: CGFloat = 3

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(story.kindLabel)
                .font(.ui(13, weight: .semibold, relativeTo: .footnote))
                .tracking(0.6)
                .foregroundStyle(Palette.rose)

            Spacer(minLength: 16)

            Text(story.keyIdea)
                .displayItalicFont(31, relativeTo: .title)
                .lineSpacing(2)
                .minimumScaleFactor(0.55)
                .foregroundStyle(Palette.coffee)

            Text(story.title)
                .font(.ui(13, relativeTo: .footnote))
                .foregroundStyle(Palette.coffeeSecondary)
                .lineLimit(2)
                .padding(.top, 18)

            Spacer(minLength: 16)

            HStack(spacing: 10) {
                CupMark(size: 34)
                Text(verbatim: "Morning Cup")
                    .displayFont(19, relativeTo: .headline)
                    .foregroundStyle(Palette.coffee)
            }
        }
        .multilineTextAlignment(.leading)
        .padding(30)
        .frame(width: Self.size.width, height: Self.size.height, alignment: .leading)
        .background(Palette.cream)
        .environment(\.colorScheme, .light)
        .environment(\.layoutDirection, story.language == "ar" ? .rightToLeft : .leftToRight)
        .dynamicTypeSize(.large)
    }

    /// Kartın PNG görseli; çizilemezse `nil`.
    func pngData() -> Data? {
        let renderer = ImageRenderer(content: self)
        renderer.scale = Self.scale
        renderer.isOpaque = true
        return renderer.uiImage?.pngData()
    }
}

/// Paylaşım sayfasına verilen öğe: görsel, okur paylaşmayı seçtiğinde üretilir.
nonisolated struct KeyIdeaShare: Transferable, Sendable {
    enum ShareError: Error {
        case renderingFailed
    }

    let story: Story

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .png) { share in
            let story = share.story
            guard let data = await MainActor.run(body: { KeyIdeaCard(story: story).pngData() }) else {
                throw ShareError.renderingFailed
            }
            return data
        }
        .suggestedFileName("morning-cup.png")
    }
}
