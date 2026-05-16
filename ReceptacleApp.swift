import SwiftUI

@main
struct ReceptacleApp: App {
    init() {
        CommandCenterFontRegistry.registerIfNeeded()
    }

    var body: some Scene {
        WindowGroup {
            AppShellView()
                .commandAppFont()
        }
    }
}
