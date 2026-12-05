import SwiftUI

/// Geçmiş sayılar: son 30 günün sayıları, en yenisi üstte. Premium okur istediğini yeniden açar;
/// ücretsiz okur listeyi görür, açmak istediğinde üyelik ekranı gelir.
struct ArchiveView: View {
    @Environment(AppModel.self) private var model
    @State private var openIssue: Issue?
    @State private var loadingDayKey: String?
    @State private var failedDayKey: String?
    @State private var isShowingPaywall = false

    var body: some View {
        let records = model.pastIssueRecords

        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                QuestionHeader(
                    question: String(localized: "Geçmiş sayılar"),
                    reason: String(localized: "Okuduğun sayılar 30 gün boyunca burada durur. İstediğini yeniden açabilirsin.")
                )

                if records.isEmpty {
                    Text("Henüz geçmiş sayın yok. Bugünün sayısını okuduğunda yarın burada görünür.")
                        .font(.ui(17, relativeTo: .body))
                        .foregroundStyle(Palette.coffeeSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    VStack(alignment: .leading, spacing: 10) {
                        ForEach(records, id: \.dayKey) { record in
                            Button {
                                open(record)
                            } label: {
                                ArchiveRow(
                                    record: record,
                                    progress: model.progress.progress(for: "issue-\(record.dayKey)"),
                                    isLocked: !model.subscription.isPremium,
                                    isLoading: loadingDayKey == record.dayKey,
                                    hasFailed: failedDayKey == record.dayKey
                                )
                            }
                            .buttonStyle(.pressable)
                            .disabled(loadingDayKey != nil)
                        }
                    }
                }
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 16)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(Palette.cream.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
        .fullScreenCover(item: $openIssue) { issue in
            ReaderView(issue: issue)
                .font(.ui(17))
                .lineSpacing(Theme.lineSpacing)
                .foregroundStyle(Palette.coffee)
        }
        .sheet(isPresented: $isShowingPaywall) {
            PaywallView(reason: .archive)
                .font(.ui(17))
                .lineSpacing(Theme.lineSpacing)
                .foregroundStyle(Palette.coffee)
        }
    }

    private func open(_ record: IssueRecord) {
        guard model.subscription.isPremium else {
            isShowingPaywall = true
            return
        }
        failedDayKey = nil
        loadingDayKey = record.dayKey
        Task {
            defer { loadingDayKey = nil }
            guard let issue = await model.openPastIssue(record) else {
                failedDayKey = record.dayKey
                return
            }
            openIssue = issue
        }
    }
}

private struct ArchiveRow: View {
    let record: IssueRecord
    let progress: IssueProgress
    let isLocked: Bool
    let isLoading: Bool
    let hasFailed: Bool

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 6) {
                Text(IssueDay(key: record.dayKey)?.date.issueDateLine ?? record.dayKey)
                    .font(.ui(17, weight: .semibold, relativeTo: .headline))
                    .multilineTextAlignment(.leading)
                Text(hasFailed ? String(localized: "Bu sayı şu an açılamıyor. Bağlantını kontrol edip tekrar dene.") : status)
                    .font(.ui(15, relativeTo: .subheadline))
                    .foregroundStyle(hasFailed ? Palette.rose : progress.isCompleted ? Palette.sageDeep : Palette.coffeeSecondary)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
            if isLoading {
                ProgressView()
            } else {
                Image(systemName: isLocked ? "lock" : "chevron.forward")
                    .scaledFont(14, weight: .medium, relativeTo: .subheadline)
                    .foregroundStyle(Palette.coffeeSecondary)
                    .accessibilityHidden(true)
            }
        }
        .foregroundStyle(Palette.coffee)
        .padding(20)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Palette.beige))
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityHint(isLocked ? Text("Premium ile açılır") : Text(""))
    }

    private var status: String {
        if progress.isCompleted { return String(localized: "Bitti") }
        if progress.isStarted { return String(localized: "Yarım kaldı") }
        return String(localized: "Okunmadı")
    }
}

#Preview {
    NavigationStack { ArchiveView() }
        .environment(AppModel())
}
