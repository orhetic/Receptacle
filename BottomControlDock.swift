import SwiftUI

private enum BottomConsoleMetrics {
    static let horizontalPadding: CGFloat = 14
    static let bottomPadding: CGFloat = 8
    static let fieldMinHeight: CGFloat = 42
    static let fieldMaxHeight: CGFloat = 112
    static let submitButtonSize: CGFloat = 40
    static let fieldToButtonGap: CGFloat = 10
    static let cornerRadius: CGFloat = 18
    static let trailingDialClearance: CGFloat = AppShellMetrics.collapsedDialReservedWidth
}

struct BottomControlDock: View {
    @Binding var draft: CaptureDraft
    @Binding var isRoutingMenuVisible: Bool
    var onChooseDestination: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: AppShellMetrics.deckControlSpacing) {
            Button(action: onChooseDestination) {
                Image(systemName: isRoutingMenuVisible ? "xmark" : "arrow.right")
                    .font(.system(size: 28, weight: .bold))
                    .foregroundStyle(Color.white.opacity(0.82))
                    .frame(width: AppShellMetrics.deckSubmitButtonSize, height: AppShellMetrics.deckSubmitButtonSize)
                    .background {
                        RoundedRectangle(cornerRadius: 22, style: .continuous)
                            .fill(.ultraThinMaterial)
                            .overlay {
                                RoundedRectangle(cornerRadius: 22, style: .continuous)
                                    .fill(Color.white.opacity(0.14))
                            }
                            .overlay {
                                RoundedRectangle(cornerRadius: 22, style: .continuous)
                                    .strokeBorder(Color.white.opacity(0.24), lineWidth: 1)
                            }
                    }
            }
            .buttonStyle(DashboardPressButtonStyle())
            .accessibilityLabel(Text(isRoutingMenuVisible ? "Close routing menu" : "Open routing menu"))
            .accessibilityHint(Text("Chooses where the current input should go"))

            ZStack(alignment: .topLeading) {
                RoundedRectangle(cornerRadius: AppShellMetrics.deckInputCornerRadius, style: .continuous)
                    .fill(.ultraThinMaterial)
                    .overlay {
                        RoundedRectangle(cornerRadius: AppShellMetrics.deckInputCornerRadius, style: .continuous)
                            .fill(Color.white.opacity(0.13))
                    }
                    .overlay {
                        RoundedRectangle(cornerRadius: AppShellMetrics.deckInputCornerRadius, style: .continuous)
                            .strokeBorder(Color.white.opacity(0.24), lineWidth: 1)
                    }

                if draft.title.isEmpty {
                    Text("Enter name...")
                        .font(.system(size: 24, weight: .bold, design: .rounded))
                        .foregroundStyle(Color.white.opacity(0.35))
                        .padding(.top, 18)
                        .padding(.leading, 22)
                }

                TextField("", text: $draft.title, axis: .vertical)
                    .font(.system(size: 24, weight: .bold, design: .rounded))
                    .foregroundStyle(Color.white)
                    .tint(Color.white)
                    .padding(.top, 16)
                    .padding(.horizontal, 22)
                    .accessibilityLabel(Text("Enter name"))
            }
            .frame(height: AppShellMetrics.deckInputHeight)
            .layoutPriority(1)
        }
        .padding(.leading, AppShellMetrics.deckSidePadding)
        .padding(.top, AppShellMetrics.deckTopPadding)
        .padding(.trailing, AppShellMetrics.deckTrailingDialClearance)
    }
}

private struct DashboardPressButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.98 : 1.0)
            .opacity(configuration.isPressed ? 0.88 : 1.0)
            .animation(.spring(response: 0.24, dampingFraction: 0.8), value: configuration.isPressed)
    }
}
