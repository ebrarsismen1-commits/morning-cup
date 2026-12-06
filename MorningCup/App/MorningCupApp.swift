import SwiftUI

@main
struct MorningCupApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var model = AppModel.live()
    @Environment(\.scenePhase) private var scenePhase

    init() {
        FontRegistry.registerBundledFonts()
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(model)
                .onAppear {
                    appDelegate.onReminderOpened = { [model] in model.openTodayFromReminder() }
                }
        }
        .onChange(of: scenePhase) { _, phase in
            // Öne gelince önceki oturumdan kalanlar, arka plana geçerken yenileri gönderilir.
            switch phase {
            case .active:
                model.flushEvents()
                Task { await model.refreshOpenLanguages() }
                Task { await model.uploadCustomInterestsIfNeeded() }
                Task { await model.syncAccount() }
                Task { await model.refreshReminders() }
            case .background:
                model.flushEvents(inBackground: true)
                model.updateWidget()
                Task { await model.syncAccount() }
            default: break
            }
        }
    }
}
