import SwiftUI

// The user said "invisible knife slices the top page, letting the halves fly away"
// This means the CONTENT itself should be sliced and fly away.

struct SlicedPageModifier: ViewModifier {
    var progress: CGFloat

    func body(content: Content) -> some View {
        GeometryReader { geo in
            ZStack {
                // Top-left half
                content
                    .clipShape(
                        Path { path in
                            path.move(to: .zero)
                            path.addLine(to: CGPoint(x: geo.size.width, y: 0))
                            path.addLine(to: CGPoint(x: 0, y: geo.size.height))
                            path.closeSubpath()
                        }
                    )
                    .offset(x: -geo.size.width * progress, y: -geo.size.height * progress)

                // Bottom-right half
                content
                    .clipShape(
                        Path { path in
                            path.move(to: CGPoint(x: geo.size.width, y: 0))
                            path.addLine(to: CGPoint(x: geo.size.width, y: geo.size.height))
                            path.addLine(to: CGPoint(x: 0, y: geo.size.height))
                            path.closeSubpath()
                        }
                    )
                    .offset(x: geo.size.width * progress, y: geo.size.height * progress)
            }
        }
    }
}
