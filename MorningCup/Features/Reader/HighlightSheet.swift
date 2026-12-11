import SwiftUI

/// Vurgulanacak (ya da vurgulanmış) bir cümle: okurken cümleye dokununca ve Kaydedilenler'deki
/// vurgulardan açılır. Cümle vurgulanır, not eklenir ya da vurgu kaldırılır.
struct HighlightSheet: View {
    /// Dokunulan cümle ve ait olduğu yazı.
    struct Target: Identifiable, Hashable {
        let storyID: String
        let storyTitle: String
        let language: String?
        let sentence: String
        /// Yazının konu etiketleri; vurguyla birlikte saklanır.
        let tags: [String]

        var id: String { Highlight.id(storyID: storyID, text: sentence) }

        init(storyID: String, storyTitle: String, language: String?, sentence: String, tags: [String] = []) {
            self.tags = tags
            self.storyID = storyID
            self.storyTitle = storyTitle
            self.language = language
            self.sentence = Highlight.normalized(sentence)
        }

        init(_ highlight: Highlight) {
            self.init(storyID: highlight.storyID, storyTitle: highlight.storyTitle, language: highlight.language, sentence: highlight.text, tags: highlight.tags ?? [])
        }
    }

    let target: Target

    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var note = ""

    private var existing: Highlight? {
        model.highlights.highlight(target.sentence, in: target.storyID)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text(target.sentence)
                    .displayItalicFont(22, relativeTo: .title3)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.leading, 14)
                    .overlay(alignment: .leading) {
                        RoundedRectangle(cornerRadius: 2).fill(Palette.rose).frame(width: 3)
                    }

                Text(target.storyTitle)
                    .font(.ui(15, relativeTo: .subheadline))
                    .foregroundStyle(Palette.coffeeSecondary)
                    .fixedSize(horizontal: false, vertical: true)

                TextField("Not ekle (isteğe bağlı)", text: $note, axis: .vertical)
                    .font(.ui(17, relativeTo: .body))
                    .lineLimit(2...5)
                    .padding(14)
                    .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Palette.card))

                Button(existing == nil ? "Vurgula" : "Kaydet") {
                    model.highlights.save(
                        target.sentence, note: note,
                        storyID: target.storyID, storyTitle: target.storyTitle, language: target.language, tags: target.tags
                    )
                    dismiss()
                }
                .buttonStyle(.pill)

                if let existing {
                    Button("Vurguyu kaldır") {
                        model.highlights.remove(existing.id)
                        dismiss()
                    }
                    .font(.ui(15, relativeTo: .subheadline))
                    .foregroundStyle(Palette.rose)
                    .frame(maxWidth: .infinity, minHeight: 44)
                }
            }
            .padding(24)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(Palette.cream.ignoresSafeArea())
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .font(.ui(17))
        .foregroundStyle(Palette.coffee)
        .onAppear { note = existing?.note ?? "" }
    }
}
