import ActivityKit
import Foundation

/// Yarım kalan sayının Canlı Etkinlik'ini widget özetiyle aynı tutar: sayı başlayınca açılır, sayfa
/// değiştikçe güncellenir, sayı bitince ya da gün değişince kapanır. Okur Canlı Etkinlikleri iOS
/// Ayarlar'dan kapattıysa hiçbir şey yapmaz.
struct ReadingLiveActivityController {
    func sync(with snapshot: WidgetSnapshot) {
        let activities = Activity<ReadingActivityAttributes>.activities
        guard let state = ReadingActivityAttributes.ContentState(snapshot: snapshot) else {
            end(activities.map(\.id))
            return
        }

        let current = activities.first { $0.attributes.dayKey == snapshot.dayKey && $0.activityState == .active }
        end(activities.map(\.id).filter { $0 != current?.id })

        if let current {
            guard current.content.state != state else { return }
            let id = current.id
            Task { await Self.apply(to: [id], newState: state) }
        } else if ActivityAuthorizationInfo().areActivitiesEnabled {
            // Etkinlik yalnızca uygulama öndeyken başlatılabilir; arka plandaki deneme sessizce geçilir.
            _ = try? Activity.request(
                attributes: ReadingActivityAttributes(dayKey: snapshot.dayKey),
                content: ActivityContent(state: state, staleDate: nil),
                pushType: nil
            )
        }
    }

    private func end(_ ids: [String]) {
        guard !ids.isEmpty else { return }
        Task { await Self.apply(to: ids, newState: nil) }
    }

    /// `Activity` eşzamanlılık sınırını geçemez; etkinlikler kimlikleriyle yeniden bulunur.
    /// `newState` verilirse güncellenir, verilmezse kapatılır.
    private nonisolated static func apply(to ids: [String], newState: ReadingActivityAttributes.ContentState?) async {
        for activity in Activity<ReadingActivityAttributes>.activities where ids.contains(activity.id) {
            if let newState {
                await activity.update(ActivityContent(state: newState, staleDate: nil))
            } else {
                await activity.end(nil, dismissalPolicy: .immediate)
            }
        }
    }
}
