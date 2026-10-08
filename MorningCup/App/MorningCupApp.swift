import SwiftUI

@main
struct MorningCupApp: App {
    @State private var model = AppModel()

    init() {
        FontRegistry.registerBundledFonts()
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(model)
        }
    }
}
