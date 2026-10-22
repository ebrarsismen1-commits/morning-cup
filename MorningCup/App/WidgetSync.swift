import Foundation
import WidgetKit

extension WidgetSnapshot {
    /// Sayının durumundan ve okuma ilerlemesinden widget özetini çıkarır. Yükleniyor ya da hata
    /// durumlarında `nil` döner; widget o zaman son bilinen özeti göstermeye devam eder.
    init?(state: AppModel.IssueState, progress: IssueProgress, day: IssueDay) {
        switch state {
        case .loading, .failed:
            return nil
        case .delayed:
            self.init(dayKey: day.key, status: .delayed)
        case .ready(let issue):
            let pages = issue.pages
            let index = min(progress.currentPageIndex, max(pages.count - 1, 0))
            // Sayı bittiyse sıradaki sayfa yerine sayının ilk story'si gösterilir.
            let next = progress.isCompleted ? pages.first : pages.indices.contains(index) ? pages[index] : nil
            self.init(
                dayKey: day.key,
                status: .ready,
                estimatedMinutes: issue.estimatedMinutes,
                pageCount: pages.count,
                currentPage: index,
                isStarted: progress.isStarted,
                isCompleted: progress.isCompleted,
                nextKicker: next?.kicker,
                nextTitle: next?.title
            )
        }
    }
}

/// Widget'a günün sayısının özetini yazar ve özet değiştiyse widget'ı yeniler.
protocol WidgetPublishing {
    func publish(_ snapshot: WidgetSnapshot)
}

struct WidgetCenterPublisher: WidgetPublishing {
    var store = WidgetSnapshotStore()

    func publish(_ snapshot: WidgetSnapshot) {
        guard store.save(snapshot) else { return }
        WidgetCenter.shared.reloadTimelines(ofKind: WidgetSnapshot.widgetKind)
    }
}
