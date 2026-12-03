import SwiftUI

struct InterestsView: View {
    enum Mode {
        /// Onboarding'in ikinci sorusu.
        case onboarding(step: Int, total: Int)
        /// Profil'den açılan düzenleme ekranı.
        case edit
    }

    static let recommendedSelection = 3

    let mode: Mode
    var onFinish: () -> Void = {}

    @Environment(AppModel.self) private var model
    @State private var selection: Set<Interest> = []
    @State private var didSave = false

    private var isOnboarding: Bool {
        if case .onboarding = mode { return true }
        return false
    }

    private var hasChanges: Bool { selection != model.preferences.interests }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 32) {
                if case .onboarding(let step, let total) = mode {
                    OnboardingProgress(step: step, total: total)
                        .padding(.top, 8)
                }

                QuestionHeader(
                    question: isOnboarding ? String(localized: "Hangi konular sabahını güzelleştirir?") : String(localized: "İlgi alanların"),
                    reason: isOnboarding
                        ? String(localized: "En az \(Self.recommendedSelection) konu seç. Seçtiklerinin komşu konularından da arada sürprizler gelir.")
                        : String(localized: "Değişiklikler yarın sabahki sayından itibaren seçime yansır; bugünün sayısı aynı kalır.")
                )

                ForEach(InterestFamily.allCases) { family in
                    VStack(alignment: .leading, spacing: 14) {
                        SectionHeading(family.title)
                        FlowLayout(spacing: 10, lineSpacing: 10) {
                            ForEach(family.interests) { interest in
                                InterestChip(title: interest.title, isSelected: selection.contains(interest)) {
                                    toggle(interest)
                                }
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 24)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(Palette.cream.ignoresSafeArea())
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 12) {
                if isOnboarding {
                    Text(selectionNote)
                        .font(.ui(15, relativeTo: .subheadline))
                        .foregroundStyle(Palette.coffeeSecondary)
                        .contentTransition(.numericText())
                        .animation(.default, value: selection.count)
                }
                Button(action: save) {
                    if isOnboarding {
                        ArrowLabel(title: String(localized: "Devam et"))
                    } else if didSave && !hasChanges {
                        Label("Kaydedildi", systemImage: "checkmark")
                    } else {
                        Text("Kaydet")
                    }
                }
                .buttonStyle(.pill)
                .disabled(selection.isEmpty || (!isOnboarding && !hasChanges))
            }
            .padding(.horizontal, 24)
            .padding(.top, 12)
            .padding(.bottom, 8)
            .bottomBarBackground(Palette.cream)
        }
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            selection = model.preferences.interests
            didSave = false
        }
    }

    private var selectionNote: String {
        switch selection.count {
        case 0: String(localized: "Henüz bir konu seçmedin.")
        case 1..<Self.recommendedSelection: String(localized: "\(selection.count) konu seçtin; \(Self.recommendedSelection) ve üstü daha iyi bir seçki demek.")
        default: String(localized: "\(selection.count) konu seçtin. Güzel bir karışım.")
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
}

private struct InterestChip: View {
    let title: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if isSelected {
                    Image(systemName: "checkmark")
                        .scaledFont(13, weight: .semibold, relativeTo: .footnote)
                }
                Text(title)
                    .font(.ui(15, weight: isSelected ? .medium : .regular, relativeTo: .subheadline))
            }
            .foregroundStyle(isSelected ? .white : Palette.coffee)
            .padding(.horizontal, 18)
            .frame(minHeight: 44)
            .background(Capsule().fill(isSelected ? Palette.rose : Palette.beige))
            .animation(.easeOut(duration: 0.15), value: isSelected)
        }
        .buttonStyle(.pressable)
        .sensoryFeedback(.selection, trigger: isSelected)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

#Preview {
    NavigationStack { InterestsView(mode: .onboarding(step: 2, total: 4)) }
        .environment(AppModel())
}
