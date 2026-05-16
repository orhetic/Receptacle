import SwiftUI

struct NeonPageView: View {
    let mode: AppMode

    var body: some View {
        Group {
            if mode == .whiteIsland {
                IslandView()
            } else {
                mode.color
                    .ignoresSafeArea()
            }
        }
    }
}
