import SwiftUI

@main
struct MorningCupApp: App {
    @State private var model = AppModel.live()
    @Environment(\.scenePhase) private var scenePhase

    init() {
        FontRegistry.registerBundledFonts()
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(model)
        }
        .onChange(of: scenePhase) { _, phase in
            // Öne gelince önceki oturumdan kalanlar, arka plana geçerken yenileri gönderilir.
            switch phase {
            case .active:
                model.flushEvents()
                Task { await model.syncAccount() }
            case .background:
                model.flushEvents(inBackground: true)
                model.updateWidget()
                Task { await model.syncAccount() }
            default: break
            }
        }
    }
}
