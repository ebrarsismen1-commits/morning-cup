import SwiftUI

struct InterestsView: View {
    enum Mode {
        case onboarding
        /// Alt menüdeki "İlgi alanları" sekmesi.
        case tab
    }

    static let recommendedSelection = 3

    let mode: Mode
    var onFinish: () -> Void = {}

    @Environment(AppModel.self) private var model
    @State private var selection: Set<Interest> = []
    @State private var didSave = false

    private var hasChanges: Bool { selection != model.preferences.interests }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                VStack(alignment: .leading, spacing: 10) {
                    Text(mode == .onboarding ? "İlgi alanlarını seç" : "İlgi alanların")
                        .font(.display(42, relativeTo: .largeTitle))
                    Text(mode == .onboarding
                         ? "Seni daha iyi bir seçkiyle karşılayalım. En az \(Self.recommendedSelection) konu seçmeni öneririz."
                         : "Değişiklikler yarın sabahki sayından itibaren seçime yansır; bugünün sayısı aynı kalır.")
                        .font(.ui(15, relativeTo: .subheadline))
                        .foregroundStyle(Palette.coffeeSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.top, mode == .onboarding ? 56 : 24)

                FlowLayout(spacing: 10, lineSpacing: 12) {
                    ForEach(Interest.allCases) { interest in
                        InterestChip(title: interest.title, isSelected: selection.contains(interest)) {
                            toggle(interest)
                        }
                    }
                }
            }
            .padding(.horizontal, 24)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(alignment: .topTrailing) {
            Image(systemName: "leaf")
                .font(.system(size: 120, weight: .ultraLight))
                .foregroundStyle(Palette.sage)
                .rotationEffect(.degrees(-30))
                .offset(x: 30, y: -10)
                .accessibilityHidden(true)
        }
        .background(Palette.cream.ignoresSafeArea())
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 14) {
                Button(action: save) {
                    if mode == .onboarding {
                        ArrowLabel(title: "Devam et")
                    } else if didSave && !hasChanges {
                        Label("Kaydedildi", systemImage: "checkmark")
                    } else {
                        Text("Kaydet")
                    }
                }
                .buttonStyle(.pill)
                .disabled(selection.isEmpty || (mode == .tab && !hasChanges))

                if mode == .onboarding {
                    Button("Şimdilik atla", action: skip)
                        .font(.ui(14, relativeTo: .subheadline))
                        .foregroundStyle(Palette.rose)
                        .underline()
                }
            }
            .padding(.horizontal, 24)
            .padding(.top, 12)
            .padding(.bottom, 8)
            .background(Palette.cream.ignoresSafeArea(edges: .bottom))
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(mode == .tab ? .hidden : .automatic, for: .navigationBar)
        .onAppear {
            selection = model.preferences.interests
            didSave = false
        }
    }

    private func toggle(_ interest: Interest) {
        if selection.contains(interest) {
            selection.remove(interest)
        } else {
            selection.insert(interest)
        }
    }

    private func save() {
        model.preferences.interests = selection
        didSave = true
        onFinish()
    }

    private func skip() {
        model.preferences.interests = []
        onFinish()
    }
}

private struct InterestChip: View {
    let title: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if isSelected {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 15))
                }
                Text(title)
                    .font(.ui(15, weight: isSelected ? .medium : .regular, relativeTo: .subheadline))
            }
            .foregroundStyle(isSelected ? .white : Palette.coffee)
            .padding(.horizontal, 18)
            .padding(.vertical, 11)
            .background(Capsule().fill(isSelected ? Palette.rose : Palette.beige))
            .animation(.easeOut(duration: 0.15), value: isSelected)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

#Preview {
    NavigationStack { InterestsView(mode: .onboarding) }
        .environment(AppModel())
}
