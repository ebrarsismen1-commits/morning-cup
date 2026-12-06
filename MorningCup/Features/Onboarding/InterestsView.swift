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
    @State private var isAddingCustom = false
    @State private var isShowingPaywall = false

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
                    question: isOnboarding ? String(localized: "Hangi konuları seversin?") : String(localized: "İlgi alanların"),
                    reason: isOnboarding
                        ? String(localized: "En az \(Self.recommendedSelection) konu seç.")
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

                customSection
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
        .sheet(isPresented: $isAddingCustom) {
            CustomInterestSheet()
        }
        .sheet(isPresented: $isShowingPaywall) {
            PaywallView(reason: .customInterest)
        }
        .onAppear {
            selection = model.preferences.interests
            didSave = false
        }
    }

    /// "Diğer": premium okur listede olmayan bir konuyu kendisi yazar (`CustomInterest`).
    private var customSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionHeading(String(localized: "Diğer"))
            FlowLayout(spacing: 10, lineSpacing: 10) {
                ForEach(model.preferences.customInterests, id: \.self) { label in
                    InterestChip(title: label, isSelected: true) {
                        model.saveCustomInterests(model.preferences.customInterests.filter { $0 != label })
                    }
                    .accessibilityHint(Text("Kaldırmak için dokun"))
                }
                if model.preferences.customInterests.count < CustomInterest.maxCount {
                    AddCustomInterestChip(isPremium: model.subscription.isPremium) {
                        if model.subscription.isPremium {
                            isAddingCustom = true
                        } else {
                            isShowingPaywall = true
                        }
                    }
                }
            }
            Text(model.subscription.isPremium
                 ? String(localized: "Listede olmayan bir konuyu yaz. Her hafta okurların yazdığı konular için yazı hazırlıyoruz; hazır olunca sayına gelir.")
                 : String(localized: "Premium ile listede olmayan konuları kendin yazabilirsin; her hafta bu konular için yazı hazırlıyoruz."))
                .font(.ui(14, relativeTo: .footnote))
                .foregroundStyle(Palette.coffeeSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var selectionNote: String {
        switch selection.count {
        case 0: String(localized: "Henüz bir konu seçmedin.")
        case 1..<Self.recommendedSelection: String(localized: "\(selection.count) konu seçtin. En az \(Self.recommendedSelection) öneriyoruz.")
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

/// "Diğer" düğmesi; premium değilse küçük bir Premium etiketi taşır.
private struct AddCustomInterestChip: View {
    let isPremium: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: "plus")
                    .scaledFont(13, weight: .semibold, relativeTo: .footnote)
                Text("Diğer")
                    .font(.ui(15, weight: .medium, relativeTo: .subheadline))
                if !isPremium {
                    Text("Premium")
                        .font(.ui(11, weight: .semibold, relativeTo: .caption2))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(Palette.rose))
                }
            }
            .foregroundStyle(Palette.rose)
            .padding(.horizontal, 18)
            .frame(minHeight: 44)
            .background(Capsule().strokeBorder(Palette.rose, style: StrokeStyle(lineWidth: 1.5, dash: [5, 4])))
            .contentShape(Capsule())
        }
        .buttonStyle(.pressable)
    }
}

/// Premium okurun kendi ilgi alanını yazdığı sayfa.
private struct CustomInterestSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var text = ""
    @FocusState private var isFocused: Bool

    private var cleaned: String? { CustomInterest.cleaned(text) }
    private var isDuplicate: Bool {
        guard let cleaned else { return false }
        return model.preferences.customInterests.contains { CustomInterest.key($0) == CustomInterest.key(cleaned) }
    }

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 24) {
                QuestionHeader(
                    question: String(localized: "Neyi okumak istersin?"),
                    reason: String(localized: "Listede olmayan bir konu yaz, ör. satranç, bonsai, Formula 1. Hafta sonu okurların yazdığı konulara bakıyor ve bunlar için yazı hazırlıyoruz.")
                )
                TextField(String(localized: "Konu"), text: $text)
                    .font(.ui(17, relativeTo: .body))
                    .padding(16)
                    .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Palette.beige))
                    .focused($isFocused)
                    .submitLabel(.done)
                    .onSubmit(add)
                    .onChange(of: text) { _, newValue in
                        if newValue.count > CustomInterest.maxLength {
                            text = String(newValue.prefix(CustomInterest.maxLength))
                        }
                    }
                if isDuplicate {
                    Text("Bu konuyu zaten ekledin.")
                        .font(.ui(14, relativeTo: .footnote))
                        .foregroundStyle(Palette.rose)
                }
                Spacer()
                Button("Ekle", action: add)
                    .buttonStyle(.pill)
                    .disabled(cleaned == nil || isDuplicate)
            }
            .padding(24)
            .background(Palette.cream.ignoresSafeArea())
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Vazgeç") { dismiss() }
                }
            }
            .onAppear { isFocused = true }
        }
        .presentationDetents([.medium, .large])
    }

    private func add() {
        guard let cleaned, !isDuplicate else { return }
        model.saveCustomInterests(CustomInterest.adding(cleaned, to: model.preferences.customInterests))
        dismiss()
    }
}

#Preview {
    NavigationStack { InterestsView(mode: .onboarding(step: 2, total: 4)) }
        .environment(AppModel())
}
