import SwiftUI
import UIKit
import CoreText

enum CommandCenterMetrics {
    static let dockCornerRadius: CGFloat = 28
    static let dockHorizontalInset: CGFloat = 14
    static let dockBottomInset: CGFloat = 10
    static let dockInnerPadding: CGFloat = 12
    static let dockButtonSize: CGFloat = 44
    static let dockMenuSize: CGFloat = 52
    static let dockSurfaceHeight: CGFloat = 132
    static let dockOverlayToastOffset: CGFloat = 128
}

enum CommandCenterFontRegistry {
    private static var didRegister = false

    static func registerIfNeeded() {
        guard !didRegister else { return }
        didRegister = true

        let bundle = Bundle.main
        let fontNames = [
            "AtkinsonHyperlegible-Regular",
            "AtkinsonHyperlegible-Bold",
            "AtkinsonHyperlegible-Italic",
            "AtkinsonHyperlegible-BoldItalic"
        ]

        for fontName in fontNames {
            guard let url = bundle.url(forResource: fontName, withExtension: "ttf") else { continue }
            CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        }
    }
}

struct CommandCenterHaptics {
    static let shared = CommandCenterHaptics()

    func tap() {
        #if canImport(UIKit)
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        #endif
    }

    func selection() {
        #if canImport(UIKit)
        UISelectionFeedbackGenerator().selectionChanged()
        #endif
    }
}

extension UIApplication {
    static func dismissActiveKeyboard() {
        #if canImport(UIKit)
        shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
        #endif
    }
}

private struct CommandCenterAppFontModifier: ViewModifier {
    func body(content: Content) -> some View {
        let font = Font.custom("Atkinson Hyperlegible", size: 17, relativeTo: .body)
        return content
            .font(font)
            .environment(\.font, font)
    }
}

private struct CommandCenterSelectionHapticModifier<Value: Equatable>: ViewModifier {
    var trigger: Value

    func body(content: Content) -> some View {
        content.onChange(of: trigger) { _, _ in
            CommandCenterHaptics.shared.selection()
        }
    }
}

private struct CommandCenterDismissKeyboardToolbarModifier: ViewModifier {
    func body(content: Content) -> some View {
        content.toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button {
                    UIApplication.dismissActiveKeyboard()
                } label: {
                    Image(systemName: "keyboard.chevron.compact.down")
                }
            }
        }
    }
}

private struct CommandPageBackgroundModifier: ViewModifier {
    @EnvironmentObject private var model: AppModel
    var page: AppPage? = nil

    func body(content: Content) -> some View {
        let palette = page?.palette ?? .neutral
        content
            .background(palette.background.ignoresSafeArea())
    }
}

private struct CommandCardSurfaceModifier: ViewModifier {
    @EnvironmentObject private var model: AppModel
    var page: AppPage? = nil
    var applyOverlay: Bool = false

    func body(content: Content) -> some View {
        let palette = page?.palette ?? .neutral
        let theme = applyOverlay ? model.customizationSettings.overlayTheme : .standard
        let tokens = ReceptacleOverlayTokens.tokens(for: theme, pagePalette: palette)

        content
            .background(tokens.cardFill, in: RoundedRectangle(cornerRadius: tokens.cornerRadius, style: .continuous))
            .overlay {
                if theme == .sketch {
                    SketchBox()
                        .stroke(tokens.cardStroke, lineWidth: tokens.strokeWidth)
                } else {
                    RoundedRectangle(cornerRadius: tokens.cornerRadius, style: .continuous)
                        .strokeBorder(tokens.cardStroke, lineWidth: tokens.strokeWidth)
                }
            }
            .shadow(color: .black.opacity(tokens.shadowOpacity), radius: tokens.shadowRadius, x: 0, y: tokens.shadowYOffset)
    }
}

private struct CommandFormBackgroundModifier: ViewModifier {
    @EnvironmentObject private var model: AppModel

    func body(content: Content) -> some View {
        content
            .background(Color.white.ignoresSafeArea())
    }
}

struct MetadataPill: View {
    var text: String
    var systemImage: String
    var color: Color = .accentColor

    var body: some View {
        HStack(spacing: 5) {
            Image(systemName: systemImage)
                .font(.caption2.weight(.black))
            Text(text)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .font(.caption.weight(.bold))
        .foregroundStyle(color)
        .padding(.vertical, 6)
        .padding(.horizontal, 10)
        .background(color.opacity(0.10), in: Capsule(style: .continuous))
        .overlay {
            Capsule(style: .continuous)
                .strokeBorder(color.opacity(0.16), lineWidth: 1)
        }
    }
}

struct EntityIconBadge: View {
    var systemImage: String
    var tint: Color
    var size: CGFloat = 40

    var body: some View {
        let cornerRadius = max(10, size * 0.28)
        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            .fill(
                LinearGradient(
                    colors: [tint.opacity(0.28), tint.opacity(0.10)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            .overlay {
                Image(systemName: systemImage)
                    .font(.system(size: size * 0.42, weight: .black))
                    .foregroundStyle(tint)
            }
            .frame(width: size, height: size)
            .overlay {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(tint.opacity(0.22), lineWidth: 1)
            }
    }
}

struct ReceptaclePageHeader<Content: View>: View {
    @EnvironmentObject private var model: AppModel
    var title: String
    var systemImage: String
    var iconColor: Color = .accentColor
    var applyOverlay: Bool = false
    var content: Content

    init(title: String, systemImage: String, iconColor: Color = .accentColor, applyOverlay: Bool = false, @ViewBuilder content: () -> Content) {
        self.title = title
        self.systemImage = systemImage
        self.iconColor = iconColor
        self.applyOverlay = applyOverlay
        self.content = content()
    }

    var body: some View {
        let theme = applyOverlay ? model.customizationSettings.overlayTheme : .standard
        let tokens = ReceptacleOverlayTokens.tokens(for: theme, pagePalette: .neutral)

        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center, spacing: 12) {
                EntityIconBadge(systemImage: systemImage, tint: iconColor, size: 52)
                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(.system(.largeTitle, design: .rounded).weight(.black))
                        .lineLimit(1)
                        .minimumScaleFactor(0.78)
                    Text("System-wide controls and durable app settings.")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
            }
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .background(
            Group {
                if theme == .sketch {
                    Color.white
                } else {
                    Color.white.opacity(0.4)
                        .background(.ultraThinMaterial)
                }
            },
            in: RoundedRectangle(cornerRadius: tokens.cornerRadius, style: .continuous)
        )
        .overlay {
            if theme == .sketch {
                SketchBox()
                    .stroke(tokens.cardStroke, lineWidth: tokens.strokeWidth)
            } else {
                RoundedRectangle(cornerRadius: tokens.cornerRadius, style: .continuous)
                    .strokeBorder(tokens.cardStroke, lineWidth: tokens.strokeWidth)
            }
        }
        .shadow(color: .black.opacity(tokens.shadowOpacity), radius: tokens.shadowRadius, x: 0, y: tokens.shadowYOffset)
    }
}

struct CraftSectionHeader: View {
    var title: String
    var systemImage: String
    var count: Int?

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: systemImage)
                .font(.caption.weight(.black))
                .foregroundStyle(Color.accentColor)
                .frame(width: 28, height: 28)
                .background(Color.accentColor.opacity(0.10), in: Circle())

            Text(title)
                .font(.headline.weight(.black))
                .lineLimit(1)

            if let count {
                Text("\(count)")
                    .font(.caption.weight(.black))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Color.secondary.opacity(0.10), in: Capsule(style: .continuous))
            }

            Spacer(minLength: 0)
        }
    }
}

struct CraftSummaryMetric: View {
    var title: String
    var value: String
    var systemImage: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Image(systemName: systemImage)
                .font(.caption.weight(.black))
                .foregroundStyle(Color.accentColor)
            Text(value)
                .font(.system(.title3, design: .rounded).weight(.black))
                .lineLimit(1)
                .minimumScaleFactor(0.72)
            Text(title)
                .font(.caption2.weight(.bold))
                .foregroundStyle(.secondary)
                .lineLimit(2)
                .minimumScaleFactor(0.72)
        }
        .frame(maxWidth: .infinity, minHeight: 86, alignment: .leading)
        .padding(12)
        .background(Color.accentColor.opacity(0.08), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

struct WordCountLine: View {
    var text: String

    private var wordCount: Int {
        text.split { $0.isWhitespace || $0.isNewline }.count
    }

    private var charCount: Int {
        text.count
    }

    var body: some View {
        Text("\(wordCount) words  •  \(charCount) chars")
            .font(.caption.weight(.semibold))
            .foregroundStyle(.secondary)
    }
}

struct BlockEditorBasics: View {
    @Binding var text: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Slash and block basics")
                .font(.caption.weight(.black))
                .foregroundStyle(.secondary)
            Text("Try /heading, /task, /quote, /link, /field, or --- for a divider.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

extension Date {
    var compactStamp: String {
        CommandCenterFormatters.compactDateTime.string(from: self)
    }
}

extension String {
    var nilIfBlank: String? {
        trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : self
    }
}

private enum CommandCenterFormatters {
    static let compactDateTime: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = .autoupdatingCurrent
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        return formatter
    }()
}

struct SketchWavyLine: Shape {
    var points: Int = 10
    var amplitude: CGFloat = 1.5

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let step = rect.width / CGFloat(points)
        path.move(to: CGPoint(x: 0, y: rect.height / 2))

        for i in 1...points {
            let x = CGFloat(i) * step
            // Use sine waves with different frequencies to simulate hand-drawn variance without jitter
            let wobble = sin(x * 0.5) * 0.8 + cos(x * 0.2) * 0.7
            let y = rect.height / 2 + wobble * (amplitude / 1.5)
            path.addLine(to: CGPoint(x: x, y: y))
        }
        return path
    }
}

struct SketchBox: Shape {
    var inset: CGFloat = 0

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let rect = rect.insetBy(dx: inset, dy: inset)

        // Top
        drawWavyLine(from: CGPoint(x: rect.minX, y: rect.minY), to: CGPoint(x: rect.maxX, y: rect.minY), horizontal: true, in: &path)
        // Right
        drawWavyLine(from: CGPoint(x: rect.maxX, y: rect.minY), to: CGPoint(x: rect.maxX, y: rect.maxY), horizontal: false, in: &path)
        // Bottom
        drawWavyLine(from: CGPoint(x: rect.maxX, y: rect.maxY), to: CGPoint(x: rect.minX, y: rect.maxY), horizontal: true, in: &path)
        // Left
        drawWavyLine(from: CGPoint(x: rect.minX, y: rect.maxY), to: CGPoint(x: rect.minX, y: rect.minY), horizontal: false, in: &path)

        return path
    }

    private func drawWavyLine(from: CGPoint, to: CGPoint, horizontal: Bool, in path: inout Path) {
        path.move(to: from)
        let steps = 20
        let dx = (to.x - from.x) / CGFloat(steps)
        let dy = (to.y - from.y) / CGFloat(steps)

        for i in 1...steps {
            let t = CGFloat(i)
            let progress = t / CGFloat(steps)
            // Deterministic wobble based on progress along the line
            let wobble = sin(progress * 12.0) * 0.6 + cos(progress * 7.0) * 0.4

            let targetX = from.x + t * dx
            let targetY = from.y + t * dy

            let x = targetX + (horizontal ? 0 : wobble)
            let y = targetY + (horizontal ? wobble : 0)

            path.addLine(to: CGPoint(x: x, y: y))
        }
    }
}

struct SketchCornerMarks: View {
    var color: Color = .primary
    var length: CGFloat = 8

    var body: some View {
        GeometryReader { geo in
            ZStack {
                // Top-left
                Path { path in
                    path.move(to: CGPoint(x: 0, y: length))
                    path.addLine(to: CGPoint(x: 0, y: 0))
                    path.addLine(to: CGPoint(x: length, y: 0))
                }.stroke(color, lineWidth: 1.5)

                // Top-right
                Path { path in
                    path.move(to: CGPoint(x: geo.size.width - length, y: 0))
                    path.addLine(to: CGPoint(x: geo.size.width, y: 0))
                    path.addLine(to: CGPoint(x: geo.size.width, y: length))
                }.stroke(color, lineWidth: 1.5)

                // Bottom-left
                Path { path in
                    path.move(to: CGPoint(x: 0, y: geo.size.height - length))
                    path.addLine(to: CGPoint(x: 0, y: geo.size.height))
                    path.addLine(to: CGPoint(x: length, y: geo.size.height))
                }.stroke(color, lineWidth: 1.5)

                // Bottom-right
                Path { path in
                    path.move(to: CGPoint(x: geo.size.width - length, y: geo.size.height))
                    path.addLine(to: CGPoint(x: geo.size.width, y: geo.size.height))
                    path.addLine(to: CGPoint(x: geo.size.width, y: geo.size.height - length))
                }.stroke(color, lineWidth: 1.5)
            }
        }
    }
}

struct HatchPattern: View {
    var color: Color = .primary
    var spacing: CGFloat = 4
    var angle: Angle = .degrees(45)

    var body: some View {
        GeometryReader { geo in
            Path { path in
                let size = max(geo.size.width, geo.size.height) * 2
                for i in stride(from: -size, through: size, by: spacing) {
                    path.move(to: CGPoint(x: i, y: 0))
                    path.addLine(to: CGPoint(x: i + size, y: size))
                }
            }
            .stroke(color, lineWidth: 0.5)
            .rotationEffect(angle)
            .clipped()
        }
    }
}

struct SketchUnderline: View {
    var color: Color = .primary

    var body: some View {
        SketchWavyLine(points: 8, amplitude: 1.2)
            .stroke(color, lineWidth: 1.5)
            .frame(height: 3)
    }
}

extension View {
    func commandAppFont() -> some View {
        modifier(CommandCenterAppFontModifier())
    }

    func commandSelectionHaptic<Value: Equatable>(trigger: Value) -> some View {
        modifier(CommandCenterSelectionHapticModifier(trigger: trigger))
    }

    func commandDismissKeyboardToolbar() -> some View {
        modifier(CommandCenterDismissKeyboardToolbarModifier())
    }

    func commandPageBackground(page: AppPage? = nil) -> some View {
        modifier(CommandPageBackgroundModifier(page: page))
    }

    func commandCardSurface(page: AppPage? = nil, applyOverlay: Bool = false) -> some View {
        modifier(CommandCardSurfaceModifier(page: page, applyOverlay: applyOverlay))
    }

    func commandFormBackground() -> some View {
        modifier(CommandFormBackgroundModifier())
    }
}

struct AppTag: Identifiable, Hashable, Codable {
    var id: UUID
    var name: String
    var normalizedName: String
    var tintName: String?
    var createdAt: Date
    var updatedAt: Date
    var usageCount: Int

    init(
        id: UUID = UUID(),
        name: String,
        tintName: String? = nil,
        usageCount: Int = 0,
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.normalizedName = name
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
        self.tintName = tintName
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.usageCount = usageCount
    }

    var tintColor: Color {
        switch tintName?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
        case "rose", "pink":
            return Color(red: 1.00, green: 0.45, blue: 0.67)
        case "coral", "red":
            return Color(red: 1.00, green: 0.49, blue: 0.40)
        case "amber", "gold", "yellow":
            return Color(red: 1.00, green: 0.75, blue: 0.25)
        case "green":
            return Color(red: 0.29, green: 0.78, blue: 0.52)
        case "teal":
            return Color(red: 0.26, green: 0.72, blue: 0.78)
        case "blue":
            return Color(red: 0.35, green: 0.62, blue: 1.00)
        case "purple":
            return Color(red: 0.68, green: 0.52, blue: 1.00)
        case "gray":
            return Color(red: 0.55, green: 0.60, blue: 0.66)
        default:
            return Color(red: 0.96, green: 0.55, blue: 0.70)
        }
    }
}

struct TagAssignment: Identifiable, Hashable, Codable {
    var id: UUID
    var tagID: UUID
    var targetID: UUID
    var targetType: String
    var createdAt: Date

    init(
        id: UUID = UUID(),
        tagID: UUID,
        targetID: UUID,
        targetType: String,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.tagID = tagID
        self.targetID = targetID
        self.targetType = targetType
        self.createdAt = createdAt
    }
}

struct MoodLog: Identifiable, Hashable, Codable {
    var id: UUID
    var createdAt: Date
    var moodLabel: String
    var energy: Double
    var stress: Double
    var pain: Double
    var clarity: Double
    var note: String?
    var weatherSummary: String?
    var locationLabel: String?
    var moneySnapshot: String?
    var vehicleChargePercent: Double?
    var tags: [AppTag]

    init(
        id: UUID = UUID(),
        createdAt: Date = Date(),
        moodLabel: String,
        energy: Double,
        stress: Double,
        pain: Double,
        clarity: Double,
        note: String? = nil,
        weatherSummary: String? = nil,
        locationLabel: String? = nil,
        moneySnapshot: String? = nil,
        vehicleChargePercent: Double? = nil,
        tags: [AppTag] = []
    ) {
        self.id = id
        self.createdAt = createdAt
        self.moodLabel = moodLabel
        self.energy = Self.clampedMetric(energy)
        self.stress = Self.clampedMetric(stress)
        self.pain = Self.clampedMetric(pain)
        self.clarity = Self.clampedMetric(clarity)
        self.note = note
        self.weatherSummary = weatherSummary
        self.locationLabel = locationLabel
        self.moneySnapshot = moneySnapshot
        self.vehicleChargePercent = vehicleChargePercent
        self.tags = tags
    }

    private static func clampedMetric(_ value: Double) -> Double {
        guard value.isFinite else { return 0 }
        return max(0, min(1, value))
    }
}

struct PageRouteOption: Identifiable, Hashable {
    var page: AppPage

    var id: AppPage { page }
    var title: String { page.displayName }
    var icon: String { page.iconName }
    var tint: Color { page.accentColor }
}

extension AppPage {
    static var dashboardRouteOptions: [PageRouteOption] {
        allCases.map(PageRouteOption.init(page:))
    }
}

enum TagRepository {
    static let seedTags: [AppTag] = [
        AppTag(name: "Overwhelmed", tintName: "rose", usageCount: 12),
        AppTag(name: "Charging", tintName: "amber", usageCount: 5),
        AppTag(name: "In pain", tintName: "coral", usageCount: 8),
        AppTag(name: "Stuck", tintName: "purple", usageCount: 9),
        AppTag(name: "Clear", tintName: "blue", usageCount: 7),
        AppTag(name: "Low Power", tintName: "gray", usageCount: 14),
        AppTag(name: "Errands", tintName: "green", usageCount: 4),
        AppTag(name: "Money", tintName: "amber", usageCount: 21),
        AppTag(name: "Car", tintName: "teal", usageCount: 6),
        AppTag(name: "Home", tintName: "pink", usageCount: 11),
        AppTag(name: "Mood", tintName: "rose", usageCount: 23),
        AppTag(name: "Memory", tintName: "purple", usageCount: 18),
        AppTag(name: "Idea", tintName: "blue", usageCount: 10),
        AppTag(name: "Urgent", tintName: "coral", usageCount: 15),
        AppTag(name: "Waiting", tintName: "gray", usageCount: 8),
        AppTag(name: "Research", tintName: "teal", usageCount: 13)
    ]
}

struct TagPillView: View {
    var tag: AppTag
    var showsCount: Bool = true
    var compact: Bool = false

    var body: some View {
        HStack(spacing: 7) {
            Text(tag.name)
                .font(.system(size: compact ? 13 : 14, weight: .semibold, design: .rounded))
                .lineLimit(1)
                .minimumScaleFactor(0.8)

            if showsCount {
                Text("\(tag.usageCount)")
                    .font(.caption.weight(.black))
                    .foregroundStyle(tag.tintColor.opacity(0.82))
            }
        }
        .foregroundStyle(.primary)
        .padding(.vertical, compact ? 8 : 10)
        .padding(.horizontal, compact ? 12 : 14)
        .background(
            LinearGradient(
                colors: [
                    tag.tintColor.opacity(0.24),
                    tag.tintColor.opacity(0.12)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .clipShape(Capsule(style: .continuous))
        )
        .overlay {
            Capsule(style: .continuous)
                .strokeBorder(tag.tintColor.opacity(0.22), lineWidth: 1)
        }
        .contentShape(Capsule(style: .continuous))
    }
}

struct TagChipsView: View {
    var tags: [String]
    var compact: Bool = true

    private var normalizedTags: [String] {
        var seen = Set<String>()
        var result: [String] = []
        for tag in tags {
            let trimmed = tag.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { continue }
            let key = trimmed.lowercased()
            guard !seen.contains(key) else { continue }
            seen.insert(key)
            result.append(trimmed)
        }
        return result
    }

    var body: some View {
        LazyVGrid(
            columns: [GridItem(.adaptive(minimum: compact ? 88 : 104), spacing: 8)],
            alignment: .leading,
            spacing: 8
        ) {
            ForEach(normalizedTags, id: \.self) { tag in
                Text(tag)
                    .font(.system(size: compact ? 12 : 13, weight: .semibold, design: .rounded))
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                    .foregroundStyle(.primary)
                    .padding(.vertical, compact ? 7 : 9)
                    .padding(.horizontal, compact ? 11 : 13)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        Capsule(style: .continuous)
                            .fill(Color.white.opacity(0.12))
                    )
                    .overlay {
                        Capsule(style: .continuous)
                            .strokeBorder(Color.white.opacity(0.16), lineWidth: 1)
                    }
            }
        }
    }
}

struct TagCloudView: View {
    var tags: [AppTag]

    var body: some View {
        LazyVGrid(
            columns: [GridItem(.adaptive(minimum: 104), spacing: 8)],
            alignment: .leading,
            spacing: 8
        ) {
            ForEach(tags) { tag in
                TagPillView(tag: tag)
            }
        }
    }
}

struct RouteMenuRow: View {
    var option: PageRouteOption

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: option.icon)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(Color.black.opacity(0.84))
                .frame(width: 22, height: 22)

            Text(option.title)
                .font(.custom("Atkinson Hyperlegible", size: 16, relativeTo: .body))
                .fontWeight(.semibold)
                .foregroundStyle(Color.black.opacity(0.88))
                .lineLimit(1)

            Spacer(minLength: 0)
        }
        .frame(height: 38)
        .padding(.horizontal, 10)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color.white.opacity(0.72))
        )
        .overlay {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(Color.black.opacity(0.06), lineWidth: 1)
        }
    }
}

struct RouteMenuView: View {
    @EnvironmentObject private var model: AppModel
    var options: [PageRouteOption] = AppPage.dashboardRouteOptions
    var onSelect: (AppPage) -> Void

    var body: some View {
        let theme = model.customizationSettings.overlayTheme
        let tokens = ReceptacleOverlayTokens.tokens(for: theme, pagePalette: .neutral)

        VStack(alignment: .leading, spacing: 6) {
            ForEach(options) { option in
                Button {
                    onSelect(option.page)
                } label: {
                    RouteMenuRow(option: option)
                }
                .buttonStyle(.plain)
                .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .accessibilityLabel(Text(option.title))
                .accessibilityHint(Text("Switches to \(option.title)"))
            }
        }
        .padding(8)
        .frame(width: 194, alignment: .leading)
        .background(
            Group {
                if theme == .sketch {
                    Color.white
                } else {
                    Color.white.opacity(0.9)
                        .background(.ultraThinMaterial)
                }
            },
            in: RoundedRectangle(cornerRadius: tokens.cornerRadius, style: .continuous)
        )
        .overlay {
            if theme == .sketch {
                SketchBox()
                    .stroke(tokens.cardStroke, lineWidth: tokens.strokeWidth)

                SketchCornerMarks(color: tokens.cardStroke.opacity(0.4), length: 12)
            } else {
                RoundedRectangle(cornerRadius: tokens.cornerRadius, style: .continuous)
                    .strokeBorder(tokens.cardStroke, lineWidth: tokens.strokeWidth)
            }
        }
        .shadow(color: Color.black.opacity(tokens.shadowOpacity), radius: tokens.shadowRadius, x: 0, y: tokens.shadowYOffset)
    }
}

struct MoodMetricBar: View {
    var label: String
    var value: Double
    var tint: Color

    private var clampedValue: Double {
        max(0, min(1, value))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(label)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                Spacer(minLength: 0)
                Text("\(Int((clampedValue * 100).rounded()))%")
                    .font(.caption.weight(.black))
                    .foregroundStyle(tint)
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule(style: .continuous)
                        .fill(Color.white.opacity(0.12))
                    Capsule(style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [tint.opacity(0.95), tint.opacity(0.55)],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .frame(width: max(12, geo.size.width * clampedValue))
                }
            }
            .frame(height: 8)
        }
    }
}

struct MoodCardView: View {
    var log: MoodLog

    private var moodTint: Color {
        log.moodLabel.lowercased().contains("pain") ? Color(red: 1.00, green: 0.47, blue: 0.60) : Color(red: 1.00, green: 0.38, blue: 0.70)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(log.moodLabel)
                        .font(.system(.title3, design: .rounded).weight(.black))
                        .foregroundStyle(.primary)
                        .lineLimit(2)
                    Text(log.createdAt.formatted(date: .abbreviated, time: .shortened))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
                MetadataPill(text: "\(Int((log.energy * 100).rounded()))%", systemImage: "bolt.fill", color: Color(red: 1.00, green: 0.58, blue: 0.76))
            }

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 108), spacing: 8)], spacing: 8) {
                MoodMetricTile(label: "Energy", value: log.energy, tint: .white.opacity(0.86))
                MoodMetricTile(label: "Stress", value: log.stress, tint: .white.opacity(0.86))
                MoodMetricTile(label: "Pain", value: log.pain, tint: .white.opacity(0.86))
                MoodMetricTile(label: "Clarity", value: log.clarity, tint: .white.opacity(0.86))
            }

            VStack(spacing: 8) {
                MoodMetricBar(label: "Energy", value: log.energy, tint: moodTint)
                MoodMetricBar(label: "Stress", value: log.stress, tint: Color(red: 1.00, green: 0.55, blue: 0.62))
                MoodMetricBar(label: "Pain", value: log.pain, tint: Color(red: 0.98, green: 0.48, blue: 0.54))
                MoodMetricBar(label: "Clarity", value: log.clarity, tint: Color(red: 0.97, green: 0.72, blue: 0.87))
            }

            VStack(alignment: .leading, spacing: 6) {
                if let weatherSummary = log.weatherSummary {
                    InfoRow(label: "Weather", value: weatherSummary)
                }
                if let locationLabel = log.locationLabel {
                    InfoRow(label: "Location", value: locationLabel)
                }
                if let moneySnapshot = log.moneySnapshot {
                    InfoRow(label: "Money", value: moneySnapshot)
                }
                if let vehicleChargePercent = log.vehicleChargePercent {
                    InfoRow(label: "Charge", value: "\(Int(vehicleChargePercent.rounded()))%")
                }
            }

            if let note = log.note, !note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                Text(note)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.primary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if !log.tags.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(log.tags) { tag in
                            TagPillView(tag: tag, compact: true)
                        }
                    }
                }
            }
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(0.30),
                            Color(red: 1.00, green: 0.64, blue: 0.80).opacity(0.20),
                            Color(red: 0.99, green: 0.76, blue: 0.90).opacity(0.12)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
        )
        .overlay {
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .strokeBorder(Color.white.opacity(0.22), lineWidth: 1)
        }
        .shadow(color: Color(red: 0.92, green: 0.42, blue: 0.70).opacity(0.18), radius: 16, x: 0, y: 8)
    }
}

private struct MoodMetricTile: View {
    var label: String
    var value: Double
    var tint: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            Text("\(Int((max(0, min(1, value)) * 100).rounded()))%")
                .font(.system(.title3, design: .rounded).weight(.black))
                .foregroundStyle(.primary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(tint.opacity(0.12), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

private struct InfoRow: View {
    var label: String
    var value: String

    var body: some View {
        HStack(spacing: 8) {
            Text(label)
                .font(.caption.weight(.black))
                .foregroundStyle(.secondary)
                .frame(width: 70, alignment: .leading)
            Text(value)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.primary)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
            Spacer(minLength: 0)
        }
    }
}

enum ArchiveSection: String, CaseIterable, Identifiable {
    case tags
    case archive
    case links

    var id: String { rawValue }

    var title: String {
        switch self {
        case .tags: return "Tags"
        case .archive: return "Archive"
        case .links: return "Links"
        }
    }
}

struct ArchivePageView: View {
    @State private var selection: ArchiveSection = .tags

    var body: some View {
        ScrollView(.vertical) {
            VStack(alignment: .leading, spacing: 16) {
                header
                segmentedSwitch

                switch selection {
                case .tags:
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Tag word bank")
                            .font(.headline.weight(.black))
                        Text("These are starter tags to show how the app can remember recurring patterns across mood, notes, links, and archived material.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                        HStack(spacing: 10) {
                            MetadataPill(text: "\(TagRepository.seedTags.count) tags", systemImage: "number", color: Color(red: 0.78, green: 0.54, blue: 1.00))
                            MetadataPill(text: "\(TagRepository.seedTags.filter { $0.usageCount > 0 }.count) active", systemImage: "sparkles", color: Color(red: 0.64, green: 0.48, blue: 1.00))
                        }
                        TagCloudView(tags: TagRepository.seedTags)
                    }
                    .padding(16)
                    .background(
                        RoundedRectangle(cornerRadius: 24, style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [
                                        Color.white.opacity(0.24),
                                        Color(red: 0.97, green: 0.93, blue: 1.00).opacity(0.14)
                                    ],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                    )
                    .overlay {
                        RoundedRectangle(cornerRadius: 24, style: .continuous)
                            .strokeBorder(Color.white.opacity(0.20), lineWidth: 1)
                    }
                case .archive:
                    ArchivePlaceholderCard(
                        title: "Archive is maturing",
                        systemImage: "archivebox.fill",
                        bodyText: "This space will become the home for completed material, historical entries, and memory layers once the tag backbone is fully wired."
                    )
                case .links:
                    ArchivePlaceholderCard(
                        title: "Links will follow",
                        systemImage: "link",
                        bodyText: "Future linked memory will tie tags to pages, cards, archived entries, and other durable objects without needing a separate system."
                    )
                }
            }
            .padding(18)
            .frame(maxWidth: 760, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .top)
        }
        .commandPageBackground()
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Archive")
                .font(.system(.largeTitle, design: .rounded).weight(.black))
                .foregroundStyle(.primary)
            Text("What has the app remembered about your life?")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)
        }
    }

    private var segmentedSwitch: some View {
        Picker("Archive section", selection: $selection) {
            ForEach(ArchiveSection.allCases) { section in
                Text(section.title).tag(section)
            }
        }
        .pickerStyle(.segmented)
        .tint(Color(red: 0.78, green: 0.54, blue: 1.00))
    }
}

private struct ArchivePlaceholderCard: View {
    var title: String
    var systemImage: String
    var bodyText: String

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center, spacing: 12) {
                EntityIconBadge(systemImage: systemImage, tint: Color(red: 0.72, green: 0.50, blue: 1.00), size: 52)
                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(.system(.title3, design: .rounded).weight(.black))
                    Text(bodyText)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(0.22),
                            Color(red: 0.97, green: 0.93, blue: 1.00).opacity(0.12)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
        )
        .overlay {
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .strokeBorder(Color.white.opacity(0.20), lineWidth: 1)
        }
    }
}

struct MoodPageView: View {
    private let sampleLog = MoodLog(
        createdAt: Date(timeIntervalSince1970: 1_715_350_200),
        moodLabel: "High, excited, inspired, sleepy",
        energy: 0.74,
        stress: 0.32,
        pain: 0.18,
        clarity: 0.71,
        note: "This is a placeholder entry for the feed while the real mood system takes shape. It is only here to establish spacing, rhythm, and hierarchy.",
        weatherSummary: "Sunny and mild",
        locationLabel: "Tingsborough Public Library",
        moneySnapshot: "$42.18",
        vehicleChargePercent: 56,
        tags: [
            AppTag(name: "High", tintName: "pink"),
            AppTag(name: "Excited", tintName: "pink"),
            AppTag(name: "Inspired", tintName: "pink"),
            AppTag(name: "Sleepy", tintName: "pink")
        ]
    )

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 22) {
                header
                MoodFeedPlaceholderCard(log: sampleLog)
            }
            .padding(.horizontal, 20)
            .padding(.top, 6)
            .padding(.bottom, AppShellMetrics.bottomChromeHeight + AppShellMetrics.dialClearance + 84)
            .frame(maxWidth: 760, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .topLeading)
        }
        .safeAreaPadding(.top, 8)
        .background(
            Color(red: 1.00, green: 0.34, blue: 0.72)
                .ignoresSafeArea()
        )
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 10) {
            Image(systemName: "heart.fill")
                .font(.system(size: 26, weight: .bold))
                .foregroundStyle(.white)

            Text("Mood")
                .font(.custom("Atkinson Hyperlegible", size: 34, relativeTo: .largeTitle))
                .fontWeight(.bold)
                .foregroundStyle(.white)
                .lineLimit(1)

            Spacer(minLength: 0)
        }
        .padding(.top, 4)
    }
}

private struct FutureMoodInsightsCard: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                EntityIconBadge(systemImage: "waveform.path.ecg.rectangle.fill", tint: Color(red: 1.00, green: 0.44, blue: 0.73), size: 48)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Graphs, patterns, and insights")
                        .font(.system(.title3, design: .rounded).weight(.black))
                    Text("This surface is ready for deeper trend views once the shell-level mood foundation settles.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(0.24),
                            Color(red: 1.00, green: 0.79, blue: 0.89).opacity(0.16)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
        )
        .overlay {
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .strokeBorder(Color.white.opacity(0.20), lineWidth: 1)
        }
    }
}

private struct MoodFeedPlaceholderCard: View {
    var log: MoodLog

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 16) {
                Text(writtenStamp(for: log.createdAt))
                    .font(.custom("Atkinson Hyperlegible", size: 17, relativeTo: .headline))
                    .fontWeight(.bold)
                    .foregroundStyle(.white)
                    .fixedSize(horizontal: false, vertical: true)

                Spacer(minLength: 0)

                VStack(alignment: .trailing, spacing: 2) {
                    Text("74")
                        .font(.custom("Atkinson Hyperlegible", size: 28, relativeTo: .title2))
                        .fontWeight(.bold)
                        .foregroundStyle(.white)
                        .monospacedDigit()
                    Text("score")
                        .font(.custom("Atkinson Hyperlegible", size: 12, relativeTo: .caption))
                        .fontWeight(.medium)
                        .foregroundStyle(Color.white.opacity(0.72))
                }
            }

            Rectangle()
                .fill(Color.white.opacity(0.24))
                .frame(height: 1)

            VStack(alignment: .leading, spacing: 10) {
                Text(log.moodLabel)
                    .font(.custom("Atkinson Hyperlegible", size: 18, relativeTo: .headline))
                    .fontWeight(.semibold)
                    .foregroundStyle(.white)

                Text(log.note ?? "")
                    .font(.custom("Atkinson Hyperlegible", size: 15, relativeTo: .body))
                    .fontWeight(.medium)
                    .foregroundStyle(Color.white.opacity(0.88))
                    .fixedSize(horizontal: false, vertical: true)
            }

            VStack(alignment: .leading, spacing: 10) {
                MoodFeedMetaRow(label: "Money", value: log.moneySnapshot ?? "")
                MoodFeedMetaRow(label: "Location", value: log.locationLabel ?? "")
                MoodFeedMetaRow(label: "Charge", value: "\(Int(log.vehicleChargePercent ?? 0))%")
            }

            MoodFeedTagRow(tags: log.tags.map(\.name))
        }
        .padding(18)
        .frame(maxWidth: 350, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(Color.white.opacity(0.10))
        )
        .overlay {
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .strokeBorder(Color.white.opacity(0.34), lineWidth: 1)
        }
    }

    private func writtenStamp(for date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = .autoupdatingCurrent
        formatter.dateFormat = "EEEE, MMMM d • h:mm a"
        return formatter.string(from: date)
    }
}

private struct MoodFeedMetaRow: View {
    var label: String
    var value: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text(label.uppercased())
                .font(.custom("Atkinson Hyperlegible", size: 11, relativeTo: .caption2))
                .fontWeight(.bold)
                .tracking(0.7)
                .foregroundStyle(Color.white.opacity(0.66))
                .frame(width: 64, alignment: .leading)

            Text(value)
                .font(.custom("Atkinson Hyperlegible", size: 15, relativeTo: .body))
                .fontWeight(.semibold)
                .foregroundStyle(.white)
                .fixedSize(horizontal: false, vertical: true)

            Spacer(minLength: 0)
        }
    }
}

private struct MoodFeedTagRow: View {
    var tags: [String]

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(tags, id: \.self) { tag in
                    Text(tag)
                        .font(.custom("Atkinson Hyperlegible", size: 13, relativeTo: .caption))
                        .fontWeight(.semibold)
                        .foregroundStyle(.white)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(
                            Capsule(style: .continuous)
                                .fill(Color.white.opacity(0.12))
                        )
                        .overlay {
                            Capsule(style: .continuous)
                                .strokeBorder(Color.white.opacity(0.24), lineWidth: 1)
                        }
                }
            }
        }
    }
}

struct GenericPageView: View {
    var page: AppPage

    var body: some View {
        Color.clear
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(page.accentColor.ignoresSafeArea())
    }
}

struct AppPageSurface: View {
    var page: AppPage

    var body: some View {
        switch page {
        case .mood:
            MoodPageView()
        case .archive, .tools, .settings, .binder, .projects, .schedule, .study:
            GenericPageView(page: page)
        }
    }
}
