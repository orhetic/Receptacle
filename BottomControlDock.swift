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
        HStack(alignment: .top, spacing: BottomConsoleMetrics.fieldToButtonGap) {
            Button(action: onChooseDestination) {
                Image(systemName: isRoutingMenuVisible ? "xmark" : "arrow.right")
                    .font(.system(size: 16, weight: .black))
                    .foregroundStyle(Color.white.opacity(0.96))
                    .frame(width: BottomConsoleMetrics.submitButtonSize, height: BottomConsoleMetrics.submitButtonSize)
                    .background {
                        RoundedRectangle(cornerRadius: BottomConsoleMetrics.cornerRadius - 4, style: .continuous)
                            .fill(.ultraThinMaterial)
                            .overlay {
                                RoundedRectangle(cornerRadius: BottomConsoleMetrics.cornerRadius - 4, style: .continuous)
                                    .fill(Color.white.opacity(0.18))
                            }
                    }
                    .overlay {
                        RoundedRectangle(cornerRadius: BottomConsoleMetrics.cornerRadius - 4, style: .continuous)
                            .strokeBorder(Color.white.opacity(0.34), lineWidth: 1)
                    }
                    .shadow(color: .white.opacity(0.10), radius: 2, x: 0, y: 0)
            }
            .buttonStyle(DashboardPressButtonStyle())
            .accessibilityLabel(Text(isRoutingMenuVisible ? "Close routing menu" : "Open routing menu"))
            .accessibilityHint(Text("Chooses where the current input should go"))

            TextField(
                "",
                text: $draft.title,
                prompt: Text("Enter name…").foregroundStyle(Color.white.opacity(0.58)),
                axis: .vertical
            )
                .textInputAutocapitalization(.words)
                .disableAutocorrection(true)
                .textFieldStyle(.plain)
                .font(.custom("Atkinson Hyperlegible", size: 16, relativeTo: .body))
                .fontWeight(.semibold)
                .foregroundStyle(Color.white.opacity(0.96))
                .tint(Color.white.opacity(0.96))
                .lineLimit(1...4)
                .frame(maxWidth: .infinity, minHeight: BottomConsoleMetrics.fieldMinHeight, maxHeight: BottomConsoleMetrics.fieldMaxHeight, alignment: .topLeading)
                .padding(.horizontal, 14)
                .padding(.vertical, 6)
                .background {
                    RoundedRectangle(cornerRadius: BottomConsoleMetrics.cornerRadius, style: .continuous)
                        .fill(.ultraThinMaterial)
                        .overlay {
                            RoundedRectangle(cornerRadius: BottomConsoleMetrics.cornerRadius, style: .continuous)
                                .fill(Color.white.opacity(0.16))
                        }
                }
                .overlay {
                    RoundedRectangle(cornerRadius: BottomConsoleMetrics.cornerRadius, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.34), lineWidth: 1)
                }
                .shadow(color: .white.opacity(0.08), radius: 2, x: 0, y: 0)
                .layoutPriority(1)
                .accessibilityLabel(Text("Enter name"))
        }
        .padding(.horizontal, BottomConsoleMetrics.horizontalPadding)
        .padding(.trailing, BottomConsoleMetrics.trailingDialClearance)
        .padding(.bottom, BottomConsoleMetrics.bottomPadding)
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
