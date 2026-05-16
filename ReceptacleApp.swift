import SwiftUI

@main
struct ReceptacleApp: App {
    @StateObject private var model: AppModel

    init() {
        CommandCenterFontRegistry.registerIfNeeded()
        _model = StateObject(wrappedValue: AppModel.live())
    }

    var body: some Scene {
        WindowGroup {
            AppShellView()
                .environmentObject(model)
                .commandAppFont()
        }
    }
}
