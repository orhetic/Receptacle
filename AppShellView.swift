import SwiftUI

struct AppShellView: View {
    @State private var selectedPage: AppPage = .mood
    @State private var captureDraft = CaptureDraft()
    @State private var isDialExpanded = false
    @State private var isRoutingMenuVisible = false
    @State private var isDialDragging = false
    @State private var dialDragStartPage: AppPage?
    @State private var dialDragStepOffset: Int = 0
    @State private var dialLastPreviewStepOffset: Int = 0
    @State private var keyboardHeight: CGFloat = 0

    var body: some View {
        GeometryReader { geo in
            let bottomChromeHeight = AppShellMetrics.bottomChromeHeight

            ZStack(alignment: .bottomLeading) {
                selectedPage.palette.background
                    .ignoresSafeArea()
                    .animation(.spring(response: 0.34, dampingFraction: 0.88), value: selectedPage)

                if isRoutingMenuVisible {
                    Color.black.opacity(0.10)
                        .ignoresSafeArea()
                        .transition(.opacity)
                        .onTapGesture {
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.9)) {
                                isRoutingMenuVisible = false
                            }
                        }
                }

                AppPageSurface(page: selectedPage)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                    .zIndex(1)

                BottomChromeLayer()
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                    .zIndex(2)

                if isRoutingMenuVisible {
                    RouteMenuView { route in
                        withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
                            selectedPage = route
                            isDialExpanded = false
                            isRoutingMenuVisible = false
                        }
                    }
                    .padding(.leading, 14)
                    .padding(.bottom, bottomChromeHeight + 18)
                    .transition(.opacity.combined(with: .scale(scale: 0.94, anchor: .bottomLeading)).combined(with: .move(edge: .bottom)))
                    .zIndex(4)
                }

                BottomControlDock(
                    draft: $captureDraft,
                    isRoutingMenuVisible: $isRoutingMenuVisible,
                    onChooseDestination: {
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.9)) {
                            isDialExpanded = false
                            isRoutingMenuVisible.toggle()
                        }
                    }
                )
                .frame(height: bottomChromeHeight, alignment: .topLeading)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
                .allowsHitTesting(!isDialExpanded)
                .zIndex(6)

                DialView(
                    selectedPage: $selectedPage,
                    isExpanded: $isDialExpanded,
                    previewPage: dialPreviewPage
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                .ignoresSafeArea(edges: [.bottom, .trailing])
                .allowsHitTesting(true)
                .zIndex(20)

                if !isDialExpanded {
                    DecorativeDialArc()
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                        .offset(x: 96, y: 84)
                        .ignoresSafeArea(edges: [.bottom, .trailing])
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                        .transition(.opacity.combined(with: .scale(scale: 0.985)))
                        .zIndex(7)
                }

                if !isDialExpanded {
                    CollapsedDialButtonSurface(page: selectedPage)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                        .offset(x: 8, y: 12)
                        .ignoresSafeArea(edges: [.bottom, .trailing])
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                        .transition(.opacity.combined(with: .scale(scale: 0.92)))
                        .zIndex(10)
                }

                if keyboardHeight > 0 {
                    KeyboardDismissBubble(bottomInset: keyboardHeight + 12) {
                        UIApplication.dismissActiveKeyboard()
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                    .padding(.trailing, 16)
                    .allowsHitTesting(true)
                    .zIndex(30)
                    .transition(.opacity.combined(with: .scale(scale: 0.92)))
                }
            }
            .simultaneousGesture(dialDragGesture(in: geo))
            .animation(.spring(response: 0.34, dampingFraction: 0.9), value: isRoutingMenuVisible)
            .animation(.spring(response: 0.3, dampingFraction: 0.86), value: keyboardHeight)
            .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillChangeFrameNotification)) { notification in
                keyboardHeight = keyboardInset(from: notification, safeAreaBottom: geo.safeAreaInsets.bottom)
            }
            .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in
                keyboardHeight = 0
            }
        }
    }

    private var dialPreviewPage: AppPage {
        if isDialDragging, let dialDragStartPage {
            return page(stepping: dialDragStartPage, by: dialDragStepOffset)
        }

        return selectedPage
    }

    private func dialHitRect(in geo: GeometryProxy) -> CGRect {
        let width = min(geo.size.width, AppShellMetrics.collapsedDialReservedWidth + 18)
        let height = min(geo.size.height, AppShellMetrics.collapsedDialReservedHeight + 18)
        return CGRect(
            x: max(0, geo.size.width - width),
            y: max(0, geo.size.height - height),
            width: width,
            height: height
        )
    }

    private func pointsPerSlot(in geo: GeometryProxy) -> CGFloat {
        max(28, geo.size.width / 12)
    }

    private func page(stepping page: AppPage, by steps: Int) -> AppPage {
        let pages = AppPage.allCases
        let count = pages.count
        let wrapped = ((page.rawValue + steps) % count + count) % count
        return AppPage(rawValue: wrapped) ?? .mood
    }

    private func dialDragGesture(in geo: GeometryProxy) -> some Gesture {
        DragGesture(minimumDistance: 4, coordinateSpace: .local)
            .onChanged { value in
                guard dialHitRect(in: geo).contains(value.startLocation) else { return }

                if !isDialDragging {
                    isDialDragging = true
                    dialDragStartPage = selectedPage
                    dialDragStepOffset = 0
                    dialLastPreviewStepOffset = 0
                    withAnimation(.spring(response: 0.32, dampingFraction: 0.82)) {
                        isDialExpanded = true
                    }
                }

                guard isDialDragging else { return }

                let pointsPerSlot = pointsPerSlot(in: geo)
                let stepOffset = Int((-value.translation.width / pointsPerSlot).rounded(.toNearestOrAwayFromZero))
                dialDragStepOffset = stepOffset

                if stepOffset != dialLastPreviewStepOffset {
                    dialLastPreviewStepOffset = stepOffset
                    CommandCenterHaptics.shared.selection()
                }
            }
            .onEnded { value in
                defer { resetDialDragState() }
                guard let dialDragStartPage else { return }

                let pointsPerSlot = pointsPerSlot(in: geo)
                let finalOffset = Int((-value.translation.width / pointsPerSlot).rounded(.toNearestOrAwayFromZero))
                let finalPage = page(stepping: dialDragStartPage, by: finalOffset)

                withAnimation(.spring(response: 0.28, dampingFraction: 0.84)) {
                    selectedPage = finalPage
                }
                withAnimation(.spring(response: 0.34, dampingFraction: 0.86)) {
                    isDialExpanded = false
                }
            }
    }

    private func resetDialDragState() {
        isDialDragging = false
        dialDragStartPage = nil
        dialDragStepOffset = 0
        dialLastPreviewStepOffset = 0
    }

    private func keyboardInset(from notification: Notification, safeAreaBottom: CGFloat) -> CGFloat {
        guard
            let frame = notification.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect
        else {
            return 0
        }

        let screenHeight = UIScreen.main.bounds.height
        let overlap = max(0, screenHeight - frame.minY - safeAreaBottom)
        return overlap > 24 ? overlap : 0
    }
}

private struct CollapsedDialButtonSurface: View {
    let page: AppPage

    var body: some View {
        Circle()
            .fill(Color.white.opacity(0.96))
            .frame(width: 112, height: 112)
            .overlay {
                Image(systemName: page.iconName)
                    .font(.system(size: 38, weight: .black))
                    .foregroundStyle(page.palette.background)
            }
            .overlay {
                Circle()
                    .strokeBorder(Color.white.opacity(0.72), lineWidth: 1)
            }
            .shadow(color: .black.opacity(0.10), radius: 14, x: 0, y: 4)
    }
}

private struct BottomChromeLayer: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        let theme = model.customizationSettings.overlayTheme
        let tokens = ReceptacleOverlayTokens.tokens(for: theme, pagePalette: .neutral)

        VStack(spacing: 0) {
            Spacer(minLength: 0)

            Rectangle()
                .fill(theme == .sketch ? Color.white : .ultraThinMaterial)
                .overlay {
                    Rectangle()
                        .fill(Color.white.opacity(0.16))
                }
                .overlay(alignment: .top) {
                    if theme == .sketch {
                        SketchWavyLine(points: 20, amplitude: 1.2)
                            .stroke(tokens.cardStroke, lineWidth: tokens.strokeWidth)
                            .frame(height: 2)
                    } else {
                        Rectangle()
                            .fill(Color.white.opacity(0.35))
                            .frame(height: 1)
                    }
                }
                .frame(height: AppShellMetrics.bottomChromeHeight)
                .shadow(color: .black.opacity(0.10), radius: 18, x: 0, y: -8)
        }
        .ignoresSafeArea(edges: .bottom)
        .allowsHitTesting(false)
    }
}

private struct BottomPanelShape: Shape {
    var bottomCornerRadius: CGFloat

    func path(in rect: CGRect) -> Path {
        let radius = max(0, bottomCornerRadius)
        var path = Path()

        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - radius))
        path.addArc(
            center: CGPoint(x: rect.maxX - radius, y: rect.maxY - radius),
            radius: radius,
            startAngle: .degrees(0),
            endAngle: .degrees(90),
            clockwise: false
        )
        path.addLine(to: CGPoint(x: rect.minX + radius, y: rect.maxY))
        path.addArc(
            center: CGPoint(x: rect.minX + radius, y: rect.maxY - radius),
            radius: radius,
            startAngle: .degrees(90),
            endAngle: .degrees(180),
            clockwise: false
        )
        path.closeSubpath()
        return path
    }
}

private struct DecorativeDialArc: View {
    var body: some View {
        Circle()
            .trim(from: 0.592, to: 0.962)
            .stroke(
                Color.white.opacity(0.18),
                style: StrokeStyle(lineWidth: 12, lineCap: .round, lineJoin: .round)
            )
            .rotationEffect(.degrees(18))
            .frame(width: 276, height: 276)
    }
}

private struct KeyboardDismissBubble: View {
    var bottomInset: CGFloat
    var dismiss: () -> Void

    var body: some View {
        Button(action: dismiss) {
            Image(systemName: "keyboard.chevron.compact.down")
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(Color.white.opacity(0.96))
                .frame(width: 44, height: 44)
                .background(.ultraThinMaterial, in: Circle())
                .overlay {
                    Circle()
                        .strokeBorder(Color.white.opacity(0.34), lineWidth: 1)
                }
        }
        .buttonStyle(.plain)
        .padding(.bottom, bottomInset)
    }
}
