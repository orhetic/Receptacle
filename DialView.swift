import SwiftUI
import UIKit

private struct DialMetrics {
    let collapsedDiameter: CGFloat
    let expandedDiameter: CGFloat
    let animatedDiameter: CGFloat
    let outerRadius: CGFloat
    let iconRingRadius: CGFloat
    let expandedItemSize: CGFloat
    let slotSpacing: Double
    let selectedAngle: Double
    let holeRatio: CGFloat

    static func forState(isExpanded: Bool) -> DialMetrics {
        let collapsedDiameter = AppShellMetrics.collapsedDialDiameter
        let expandedDiameter = AppShellMetrics.expandedDialDiameter
        let animatedDiameter = isExpanded ? expandedDiameter : collapsedDiameter
        let outerRadius = animatedDiameter * 0.5
        let expandedItemSize = max(60, min(66, expandedDiameter * 0.17))

        return DialMetrics(
            collapsedDiameter: collapsedDiameter,
            expandedDiameter: expandedDiameter,
            animatedDiameter: animatedDiameter,
            outerRadius: outerRadius,
            iconRingRadius: isExpanded ? max(128, outerRadius * 0.72) : 0,
            expandedItemSize: expandedItemSize,
            slotSpacing: 28,
            selectedAngle: 225,
            holeRatio: isExpanded ? AppShellMetrics.expandedDialRingHoleRatio : 0
        )
    }
}

struct DialView: View {
    @EnvironmentObject private var model: AppModel
    @Binding var selectedPage: AppPage
    @Binding var isExpanded: Bool
    let previewPage: AppPage

    var body: some View {
        GeometryReader { geo in
            let metrics = DialMetrics.forState(isExpanded: isExpanded)
            let center = dialCenter(in: geo, radius: metrics.outerRadius)

            ZStack {
                dialShell(metrics: metrics)
                    .frame(width: metrics.animatedDiameter, height: metrics.animatedDiameter)
                    .position(center)

                if isExpanded {
                    expandedViewport(center: center, metrics: metrics, previewPage: previewPage)
                } else {
                    collapsedViewport(center: center, metrics: metrics)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .animation(.spring(response: 0.34, dampingFraction: 0.86), value: isExpanded)
        }
    }

    private func dialCenter(in geo: GeometryProxy, radius: CGFloat) -> CGPoint {
        if isExpanded {
            return CGPoint(
                x: geo.size.width + 6,
                y: geo.size.height + 6
            )
        } else {
            return CGPoint(
                x: geo.size.width + 34,
                y: geo.size.height + 42
            )
        }
    }

    private func position(angleDegrees: Double, center: CGPoint, radius: CGFloat) -> CGPoint {
        let radians = angleDegrees * .pi / 180
        return CGPoint(
            x: center.x + CGFloat(Darwin.cos(radians)) * radius,
            y: center.y + CGFloat(Darwin.sin(radians)) * radius
        )
    }

    @ViewBuilder
    private func dialShell(metrics: DialMetrics) -> some View {
        let theme = model.customizationSettings.overlayTheme
        let tokens = ReceptacleOverlayTokens.tokens(for: theme, pagePalette: .neutral)

        ZStack {
            DonutShape(innerRatio: metrics.holeRatio)
                .fill(Color.white.opacity(isExpanded ? 0.94 : 0.92), style: FillStyle(eoFill: true))

            if theme == .sketch {
                DonutShape(innerRatio: metrics.holeRatio)
                    .stroke(tokens.cardStroke, lineWidth: tokens.strokeWidth)

                // Add some sketch hatching if expanded
                if isExpanded {
                    HatchPattern(color: tokens.cardStroke.opacity(0.12), spacing: 6)
                        .clipShape(DonutShape(innerRatio: metrics.holeRatio))
                }

                // Decorative marks
                if isExpanded {
                    SketchCornerMarks(color: tokens.cardStroke.opacity(0.4), length: 20)
                        .padding(metrics.outerRadius * 0.2)
                }
            } else {
                DonutShape(innerRatio: metrics.holeRatio)
                    .stroke(tokens.cardStroke, lineWidth: tokens.strokeWidth)
            }
        }
        .shadow(color: .black.opacity(tokens.shadowOpacity), radius: tokens.shadowRadius, x: 0, y: tokens.shadowYOffset)
    }

    @ViewBuilder
    private func collapsedViewport(center: CGPoint, metrics: DialMetrics) -> some View {
        let position = self.position(angleDegrees: 225, center: center, radius: metrics.outerRadius * 0.55)
        DialItemView(
            page: selectedPage,
            isSelected: true,
            isExpanded: false,
            size: AppShellMetrics.collapsedDialIconSize * 2.0
        )
        .position(position)
    }

    @ViewBuilder
    private func expandedViewport(center: CGPoint, metrics: DialMetrics, previewPage: AppPage) -> some View {
        ForEach(-2...2, id: \.self) { slot in
            let page = self.page(stepping: previewPage, by: slot)
            let angle = metrics.selectedAngle + Double(slot) * metrics.slotSpacing
            let position = self.position(angleDegrees: angle, center: center, radius: metrics.iconRingRadius)

            Button {
                withAnimation(.spring(response: 0.28, dampingFraction: 0.84)) {
                    selectedPage = page
                    isExpanded = false
                }
            } label: {
                DialItemView(
                    page: page,
                    isSelected: slot == 0,
                    isExpanded: true,
                    size: metrics.expandedItemSize
                )
            }
            .buttonStyle(.plain)
            .position(position)
            .accessibilityLabel(Text(page.displayName))
        }
    }

    private func page(stepping page: AppPage, by steps: Int) -> AppPage {
        let pages = AppPage.allCases
        let count = pages.count
        let wrapped = ((page.rawValue + steps) % count + count) % count
        return AppPage(rawValue: wrapped) ?? .mood
    }
}

private struct DonutShape: Shape {
    var innerRatio: CGFloat

    var animatableData: CGFloat {
        get { innerRatio }
        set { innerRatio = newValue }
    }

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let outer = CGRect(origin: .zero, size: rect.size)
        let innerSize = min(rect.width, rect.height) * innerRatio
        let inner = CGRect(
            x: rect.midX - innerSize / 2,
            y: rect.midY - innerSize / 2,
            width: innerSize,
            height: innerSize
        )

        path.addEllipse(in: outer)
        path.addEllipse(in: inner)
        return path
    }
}

private struct DialItemView: View {
    let page: AppPage
    let isSelected: Bool
    let isExpanded: Bool
    let size: CGFloat

    var body: some View {
        VStack(spacing: isExpanded ? max(3, size * 0.08) : max(2, size * 0.04)) {
            Image(systemName: page.iconName)
                .font(.system(size: isExpanded ? (isSelected ? size * 0.48 : size * 0.40) : AppShellMetrics.collapsedDialIconSize, weight: .black))

            if isExpanded {
                Text(page.displayName)
                    .font(.system(size: isSelected ? size * 0.15 : size * 0.13, weight: .black, design: .rounded))
                    .textCase(.uppercase)
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)
            }
        }
        .foregroundStyle(iconColor(for: page).opacity(isSelected ? 1.0 : 0.72))
        .shadow(color: Color.black.opacity(page == .projects ? 0.14 : 0.08), radius: 1, x: 0, y: 1)
        .frame(width: size, height: size)
        .padding(isExpanded ? 0 : 1)
        .scaleEffect(isSelected ? 1.08 : 1.0)
        .contentShape(Circle())
    }

    private func iconColor(for page: AppPage) -> Color {
        if page == .settings {
            return Color(hex: "#111111")
        }
        return page.palette.background
    }
}
