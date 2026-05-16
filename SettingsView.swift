import SwiftUI
import UniformTypeIdentifiers
#if canImport(UIKit)
import UIKit
#endif

struct SettingsView: View {
    @EnvironmentObject private var model: AppModel
    @AppStorage("appLockEnabled") private var appLockEnabled = false
    @AppStorage("commandCenterTheme") private var themeRaw = AppTheme.appleBasic.rawValue
    @AppStorage("overlayTheme") private var overlayThemeRaw = ReceptacleOverlayTheme.standard.rawValue
    @AppStorage("commandCenterAppearance") private var appearanceRaw = AppAppearanceMode.system.rawValue
    @AppStorage("commandCenterFontChoice") private var fontChoiceRaw = AppFontChoice.system.rawValue
    @AppStorage("commandCenterItemViewMode") private var itemViewModeRaw = ItemViewMode.fancy.rawValue
    @AppStorage("commandCenterReportPreset") private var reportPresetRaw = ReportExportPreset.compactProofPacket.rawValue
    @AppStorage("commandCenterLinkPreviewPolicy") private var linkPreviewPolicyRaw = LinkPreviewFetchPolicy.explicitOnly.rawValue
    @AppStorage("commandCenterReduceGradientMotion") private var reduceGradientMotion = false
    @AppStorage("commandCenterMoodReminderEnabled") private var moodReminderEnabled = false
    @AppStorage("commandCenterMoodReminderTimeInterval") private var moodReminderTimeInterval: Double = 20 * 60 * 60
    @State private var showArchiveImporter = false
    @State private var pendingImportData: Data?
    @State private var pendingImportSummary: AppArchiveSummary?
    @State private var showImportReview = false
    @State private var showGuide = false

    private var theme: AppTheme {
        AppTheme(rawValue: themeRaw) ?? .appleBasic
    }

    private var overlayTheme: ReceptacleOverlayTheme {
        ReceptacleOverlayTheme(rawValue: overlayThemeRaw) ?? .standard
    }

    private var archiveImportTypes: [UTType] {
        [UTType(filenameExtension: "occarchive") ?? .data, .json, .data]
    }

    var body: some View {
        NavigationStack {
            ScrollView(.vertical) {
                VStack(alignment: .leading, spacing: CommandCenterMetrics.sectionSpacing) {
                    header
                    appInfoPanel
                    themePanel
                    appIconPanel
                    interactionPanel
                    dataPanel
                    privacyPanel
                    guidePanel
                    countersPanel
                    gameModePanel
                    advancedPanel
                }
                .padding(.horizontal, CommandCenterMetrics.listHorizontalInset)
                .padding(.vertical, CommandCenterMetrics.listVerticalInset)
                .frame(maxWidth: 760, alignment: .leading)
                .frame(maxWidth: .infinity, alignment: .top)
            }
            .scrollBounceBehavior(.basedOnSize, axes: .vertical)
            .scrollClipDisabled(false)
            .commandPageBackground()
            .navigationTitle("")
            .navigationBarTitleDisplayMode(.inline)
            .fileImporter(isPresented: $showArchiveImporter, allowedContentTypes: archiveImportTypes, allowsMultipleSelection: false) { result in
                guard case .success(let urls) = result, let url = urls.first else { return }
                let didStart = url.startAccessingSecurityScopedResource()
                defer {
                    if didStart { url.stopAccessingSecurityScopedResource() }
                }
                do {
                    let data = try Data(contentsOf: url)
                    if let summary = model.previewArchive(data: data) {
                        pendingImportData = data
                        pendingImportSummary = summary
                        showImportReview = true
                    }
                } catch {
                    model.errorMessage = error.localizedDescription
                }
            }
            .sheet(isPresented: $showImportReview) {
                if let summary = pendingImportSummary, let data = pendingImportData {
                    ImportReviewSheet(summary: summary) {
                        model.importFullArchive(data: data)
                        syncCustomizationStorageFromModel()
                        pendingImportData = nil
                        pendingImportSummary = nil
                        showImportReview = false
                    } cancel: {
                        pendingImportData = nil
                        pendingImportSummary = nil
                        showImportReview = false
                    }
                }
            }
            .sheet(isPresented: $showGuide) {
                AppGuideView()
            }
            .onReceive(NotificationCenter.default.publisher(for: .topiaIconChangeFailed)) { notification in
                if let message = notification.object as? String {
                    model.errorMessage = message
                }
            }
            .onAppear {
                syncCustomizationStorageFromModel()
            }
            .onChange(of: themeRaw) { _, _ in persistCustomization() }
            .onChange(of: overlayThemeRaw) { _, _ in persistCustomization() }
            .onChange(of: appearanceRaw) { _, _ in persistCustomization() }
        .onChange(of: fontChoiceRaw) { _, _ in persistCustomization() }
            .onChange(of: itemViewModeRaw) { _, _ in persistCustomization() }
            .onChange(of: reportPresetRaw) { _, _ in persistCustomization() }
            .onChange(of: linkPreviewPolicyRaw) { _, _ in persistCustomization() }
            .onChange(of: reduceGradientMotion) { _, _ in persistCustomization() }
            .onChange(of: moodReminderEnabled) { _, _ in persistCustomization() }
            .onChange(of: moodReminderTimeInterval) { _, _ in persistCustomization() }
        }
    }

    private var header: some View {
        ReceptaclePageHeader(
            title: "Settings",
            systemImage: "gearshape.fill",
            iconColor: .blue,
            applyOverlay: true
        ) {
            EmptyView()
        }
    }

    private var themePanel: some View {
        SettingsPanel(title: "Display", systemImage: "paintpalette.fill") {
            VStack(alignment: .leading, spacing: 12) {
                Text("Overlay Theme")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.secondary)

                Picker("Overlay Theme", selection: $overlayThemeRaw) {
                    ForEach(ReceptacleOverlayTheme.allCases) { theme in
                        Text(theme.displayName).tag(theme.rawValue)
                    }
                }
                .pickerStyle(.segmented)
                .commandSelectionHaptic(trigger: overlayThemeRaw)
            }
            .padding(.bottom, 8)

            Picker("Theme", selection: $themeRaw) {
                ForEach(AppTheme.allCases) { theme in
                    Text(theme.displayName).tag(theme.rawValue)
                }
            }
            .pickerStyle(.menu)
            .commandSelectionHaptic(trigger: themeRaw)

            Picker("Appearance", selection: $appearanceRaw) {
                ForEach(AppAppearanceMode.allCases) { appearance in
                    Text(appearance.displayName).tag(appearance.rawValue)
                }
            }
            .pickerStyle(.segmented)
            .commandSelectionHaptic(trigger: appearanceRaw)

            Picker("Item view", selection: $itemViewModeRaw) {
                ForEach(ItemViewMode.allCases) { mode in
                    Text(mode.displayName).tag(mode.rawValue)
                }
            }
            .pickerStyle(.segmented)
            .commandSelectionHaptic(trigger: itemViewModeRaw)

            Picker("Font", selection: $fontChoiceRaw) {
                ForEach(AppFontChoice.allCases) { font in
                    Text(font.displayName).tag(font.rawValue)
                }
            }
            .pickerStyle(.menu)
            .commandSelectionHaptic(trigger: fontChoiceRaw)

            Picker("Default report export", selection: $reportPresetRaw) {
                ForEach(ReportExportPreset.allCases) { preset in
                    Text(preset.displayName).tag(preset.rawValue)
                }
            }
            .pickerStyle(.menu)
            .commandSelectionHaptic(trigger: reportPresetRaw)

            Picker("Link previews", selection: $linkPreviewPolicyRaw) {
                ForEach(LinkPreviewFetchPolicy.allCases) { policy in
                    Text(policy.displayName).tag(policy.rawValue)
                }
            }
            .pickerStyle(.menu)
            .commandSelectionHaptic(trigger: linkPreviewPolicyRaw)

            Toggle("Reduce gradient motion", isOn: $reduceGradientMotion)
                .tint(theme.accentColor)
                .commandSelectionHaptic(trigger: reduceGradientMotion)

            Toggle("Daily mood reminder", isOn: $moodReminderEnabled)
                .tint(theme.accentColor)
                .commandSelectionHaptic(trigger: moodReminderEnabled)

            if moodReminderEnabled {
                DatePicker(
                    "Reminder time",
                    selection: Binding(
                        get: { moodReminderDate },
                        set: { moodReminderTimeInterval = secondsSinceStartOfDay(for: $0) }
                    ),
                    displayedComponents: .hourAndMinute
                )
            }

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 130), spacing: 10)], spacing: 10) {
                ForEach(AppTheme.allCases) { choice in
                    Button {
                        withAnimation(.spring(response: 0.35, dampingFraction: 0.82)) {
                            themeRaw = choice.rawValue
                        }
                    } label: {
                        ThemeSwatch(theme: choice, isSelected: choice.rawValue == themeRaw)
                    }
                    .buttonStyle(.plain)
                }
            }

            VStack(alignment: .leading, spacing: 12) {
                CraftSectionHeader(title: "Theme Preview", systemImage: "sparkles", count: nil)
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 10) {
                        CraftSummaryMetric(title: "Theme", value: theme.displayName, systemImage: "paintpalette")
                        CraftSummaryMetric(title: "View", value: (ItemViewMode(rawValue: itemViewModeRaw) ?? .fancy).displayName, systemImage: "rectangle.stack")
                    }
                    VStack(alignment: .leading, spacing: 10) {
                        CraftSummaryMetric(title: "Theme", value: theme.displayName, systemImage: "paintpalette")
                        CraftSummaryMetric(title: "View", value: (ItemViewMode(rawValue: itemViewModeRaw) ?? .fancy).displayName, systemImage: "rectangle.stack")
                    }
                }
                Text("Preview cards use the same background, material, selection tint, hairlines, font, and floating-panel treatment as the editor, Binder, Search, and batch menu.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var appInfoPanel: some View {
        SettingsPanel(title: "Receptacle", systemImage: "sparkles.rectangle.stack.fill") {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 10) {
                    AppInfoTile(title: "Version", value: appVersionText, systemImage: "number")
                    AppInfoTile(title: "Update", value: "Knowledge OS", systemImage: "slider.horizontal.3")
                    AppInfoTile(title: "Privacy", value: "Local-first", systemImage: "lock.shield")
                }
                VStack(alignment: .leading, spacing: 10) {
                    AppInfoTile(title: "Version", value: appVersionText, systemImage: "number")
                    AppInfoTile(title: "Update", value: "Knowledge OS", systemImage: "slider.horizontal.3")
                    AppInfoTile(title: "Privacy", value: "Local-first", systemImage: "lock.shield")
                }
            }

            Text("This build focuses on linked knowledge cards, steadier editors, clearer settings, and local-first reliability.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var appIconPanel: some View {
        SettingsPanel(title: "App Icon", systemImage: "app.badge.fill") {
            VStack(alignment: .center, spacing: 12) {
                Spacer()
                Image(systemName: "app.badge.fill")
                    .font(.system(size: 32))
                    .foregroundStyle(.secondary.opacity(0.4))
                Text("App icon selection is being updated and will return in a future version.")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                Spacer()
            }
            .frame(maxWidth: .infinity)
            .frame(height: 140)
            .background(Color.primary.opacity(0.03), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
    }

    private var appVersionText: String {
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String
        return [version, build.map { "(\($0))" }].compactMap { $0 }.joined(separator: " ").nilIfBlank ?? "Dev"
    }

    private var interactionPanel: some View {
        SettingsPanel(title: "Interactions", systemImage: "hand.tap.fill") {
            VStack(alignment: .leading, spacing: 10) {
                Label("Long-press cards for link, duplicate, task, reminder, style, archive, and delete actions.", systemImage: "contextualmenu.and.cursorarrow")
                Label("Tap Select on list pages for multi-select and the floating bottom action menu.", systemImage: "checklist")
                Label("Merged and Experimental card modes use block rows with move, duplicate, insert, delete, and keyboard formatting tools.", systemImage: "keyboard")
                Label("Network previews stay explicit-only unless you change the link preview policy.", systemImage: "network.badge.shield.half.filled")
            }
            .font(.caption.weight(.semibold))
            .foregroundStyle(.secondary)
        }
    }

    private var privacyPanel: some View {
        SettingsPanel(title: "Privacy", systemImage: "lock.shield.fill") {
            Toggle("Require Face ID / passcode", isOn: $appLockEnabled)
                .commandSelectionHaptic(trigger: appLockEnabled)
            Divider()
            LabeledContent("AI mode", value: model.assistiveService.sendsDataOffDevice ? "Cloud enabled" : "Local rules only")
            LabeledContent("Storage", value: "SQLite + sandbox files")
            Text("Core capture, search, linking, promotion, and export stay usable offline.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private var guidePanel: some View {
        SettingsPanel(title: "Guide", systemImage: "info.circle.fill") {
            Button {
                showGuide = true
            } label: {
                Label("Open app guide", systemImage: "book")
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(.bordered)
            .controlSize(.large)
            Text("A practical index for capture, promotion, links, binder records, mood, nouns, reports, graph, export/import, and AltStore.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private var dataPanel: some View {
        SettingsPanel(title: "Data Ownership", systemImage: "externaldrive.fill") {
            Button {
                model.exportFullArchive()
            } label: {
                Label("Export full app archive", systemImage: "archivebox")
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)

            if let archiveURL = model.generatedArchiveURL {
                ShareLink(item: archiveURL) {
                    Label("Share latest archive", systemImage: "square.and.arrow.up")
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .buttonStyle(.bordered)
                .controlSize(.large)
            }

            Button {
                showArchiveImporter = true
            } label: {
                Label("Import app archive", systemImage: "tray.and.arrow.down")
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(.bordered)
            .controlSize(.large)

            if let result = model.archiveImportResult {
                Label("Last import: \(result.summary.shortDescription)", systemImage: "checkmark.circle.fill")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.green)
            }

            Text("The archive is a single local `.occarchive` file with records, links, styles, save log, and attachments. Import merges into this device rather than deleting current data.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var countersPanel: some View {
        SettingsPanel(title: "Counters", systemImage: "chart.bar.fill") {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 136), spacing: 10)], spacing: 10) {
                StatTile(title: "Notes", value: model.notes.count, systemImage: "note.text")
                StatTile(title: "Documents", value: model.documents.count, systemImage: "doc.text")
                StatTile(title: "Contacts", value: model.contacts.count, systemImage: "person.crop.circle")
                StatTile(title: "Applications", value: model.applications.count, systemImage: "building.columns")
                StatTile(title: "Appointments", value: model.appointments.count, systemImage: "calendar")
                StatTile(title: "Mood", value: model.moodEntries.count, systemImage: "gauge.with.dots.needle.bottom.50percent")
                StatTile(title: "Links", value: model.recordLinks.count, systemImage: "link")
                StatTile(title: "Attachments", value: model.attachments.count, systemImage: "paperclip")
                StatTile(title: "Saves", value: model.saveEvents.count, systemImage: "checkmark.circle")
                StatTile(title: "Lifetime inputs", value: model.lifetimeRecordInputs, systemImage: "sparkles")
            }
        }
    }

    private var gameModePanel: some View {
        SettingsPanel(title: "Case File Progress", systemImage: "sparkles") {
            GameModeSettingsPanel(
                stats: [
                    GoalStat(key: "notes", title: "Notes", value: model.notes.count, color: .blue),
                    GoalStat(key: "links", title: "Links", value: model.recordLinks.count, color: .cyan),
                    GoalStat(key: "attachments", title: "Attachments", value: model.attachments.count, color: .orange),
                    GoalStat(key: "mood", title: "Mood entries", value: model.moodEntries.count, color: .purple),
                    GoalStat(key: "followups", title: "Follow-ups", value: unresolvedFollowUps, color: .red)
                ],
                xp: model.lifetimeRecordInputs
            )
        }
    }

    private var unresolvedFollowUps: Int {
        model.notes.filter(\.followUpRequired).count +
            model.appointments.filter { !$0.followUp.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }.count +
            model.dailyLogs.filter { !$0.followUp.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }.count
    }

    private var advancedPanel: some View {
        SettingsPanel(title: "Advanced", systemImage: "wrench.and.screwdriver.fill") {
            LabeledContent("Bundle ID", value: "com.codex.Receptacle")
            LabeledContent("Minimum iOS", value: "17.0")
            LabeledContent("AltStore shape", value: "Single App ID")
            LabeledContent("Scheduled reminders", value: "\(model.reminderRules.filter(\.isEnabled).count)")

            Divider()
            NavigationLink {
                SaveLogView()
            } label: {
                Label("Save Log", systemImage: "list.bullet.rectangle.portrait")
            }
        }
    }

    private var moodReminderDate: Date {
        Calendar.current.startOfDay(for: Date()).addingTimeInterval(moodReminderTimeInterval)
    }

    private func secondsSinceStartOfDay(for date: Date) -> Double {
        let components = Calendar.current.dateComponents([.hour, .minute], from: date)
        return Double((components.hour ?? 20) * 3600 + (components.minute ?? 0) * 60)
    }

    private func syncCustomizationStorageFromModel() {
        let settings = model.customizationSettings
        themeRaw = settings.theme.rawValue
        overlayThemeRaw = settings.overlayTheme.rawValue
        appearanceRaw = settings.appearanceMode.rawValue
        fontChoiceRaw = settings.fontChoice.rawValue
        itemViewModeRaw = settings.itemViewMode.rawValue
        reportPresetRaw = settings.defaultReportExportPreset.rawValue
        linkPreviewPolicyRaw = settings.linkPreviewFetchPolicy.rawValue
        reduceGradientMotion = settings.reduceGradientMotion
        moodReminderEnabled = settings.moodReminderEnabled
        if let time = settings.moodReminderTime {
            moodReminderTimeInterval = secondsSinceStartOfDay(for: time)
        }
    }

    private func persistCustomization() {
        var settings = model.customizationSettings
        settings.theme = AppTheme(rawValue: themeRaw) ?? .appleBasic
        settings.overlayTheme = ReceptacleOverlayTheme(rawValue: overlayThemeRaw) ?? .standard
        settings.appearanceMode = AppAppearanceMode(rawValue: appearanceRaw) ?? .system
        settings.fontChoice = AppFontChoice(rawValue: fontChoiceRaw) ?? .system
        settings.itemViewMode = ItemViewMode(rawValue: itemViewModeRaw) ?? .fancy
        settings.defaultReportExportPreset = ReportExportPreset(rawValue: reportPresetRaw) ?? .compactProofPacket
        settings.linkPreviewFetchPolicy = LinkPreviewFetchPolicy(rawValue: linkPreviewPolicyRaw) ?? .explicitOnly
        settings.reduceGradientMotion = reduceGradientMotion
        settings.moodReminderEnabled = moodReminderEnabled
        settings.moodReminderTime = moodReminderEnabled ? moodReminderDate : nil
        model.saveCustomizationSettings(settings)
    }
}

private struct SettingsPanel<Content: View>: View {
    @AppStorage("commandCenterTheme") private var themeRaw = AppTheme.appleBasic.rawValue
    var title: String
    var systemImage: String
    var content: Content

    init(title: String, systemImage: String, @ViewBuilder content: () -> Content) {
        self.title = title
        self.systemImage = systemImage
        self.content = content()
    }

    private var theme: AppTheme {
        AppTheme(rawValue: themeRaw) ?? .appleBasic
    }

    var body: some View {
        VStack(alignment: .leading, spacing: CommandCenterMetrics.rowSpacing) {
            Label(title, systemImage: systemImage)
                .font(.headline.weight(.bold))
                .foregroundStyle(theme.accentColor)

            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .commandCardSurface(page: .settings, applyOverlay: true)
    }
}

private struct ThemeSwatch: View {
    var theme: AppTheme
    var isSelected: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Circle()
                    .fill(theme.accentColor)
                    .frame(width: 22, height: 22)
                Circle()
                    .fill(theme.secondaryAccent)
                    .frame(width: 22, height: 22)
                Spacer()
                if isSelected {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(theme.accentColor)
                }
            }

            Text(theme.displayName)
                .font(.caption.weight(.bold))
                .lineLimit(1)
                .minimumScaleFactor(0.78)
        }
        .padding(12)
        .frame(maxWidth: .infinity, minHeight: 86, alignment: .leading)
        .background(theme.cardMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(isSelected ? theme.accentColor.opacity(0.75) : theme.hairline, lineWidth: isSelected ? 2 : 1)
        }
    }
}

private enum ReceptacleAppIconChoice: String, CaseIterable, Identifiable {
    case primary
    case pink = "ReceptaclePink"
    case shelterPink = "ReceptacleShelterPink"
    case orbit = "ReceptacleOrbit"
    case shelterDark = "ReceptacleShelterDark"
    case fieldCrate = "ReceptacleFieldCrate"
    case paintWall = "ReceptaclePaintWall"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .primary: return "Classic"
        case .pink: return "Soft Orbit"
        case .shelterPink: return "Shelter Pink"
        case .orbit: return "Bright Orbit"
        case .shelterDark: return "Night Shelter"
        case .fieldCrate: return "Field Crate"
        case .paintWall: return "Paint Wall"
        }
    }

    var subtitle: String {
        switch self {
        case .primary: return "Default Receptacle"
        case .pink: return "Pastel glass"
        case .shelterPink: return "Hot signal"
        case .orbit: return "Clean color"
        case .shelterDark: return "Dark utility"
        case .fieldCrate: return "Survival field"
        case .paintWall: return "Loud creative"
        }
    }

    var alternateIconName: String? {
        self == .primary ? nil : rawValue
    }

    var previewColors: [Color] {
        switch self {
        case .primary: return [.pink, .orange, .cyan]
        case .pink: return [.pink.opacity(0.45), .yellow.opacity(0.75), .white]
        case .shelterPink: return [.red, .pink, .purple]
        case .orbit: return [.cyan, .pink, .orange]
        case .shelterDark: return [.black, .gray, .white]
        case .fieldCrate: return [.green, Color(red: 0.35, green: 0.42, blue: 0.12), .white]
        case .paintWall: return [.blue, .pink, .yellow]
        }
    }

    @MainActor
    func apply() {
        #if canImport(UIKit)
        guard UIApplication.shared.supportsAlternateIcons else { return }
        UIApplication.shared.setAlternateIconName(alternateIconName) { error in
            if let error {
                NotificationCenter.default.post(name: .topiaIconChangeFailed, object: "Could not change the app icon: \(error.localizedDescription)")
            }
        }
        #endif
    }
}

private extension Notification.Name {
    static let topiaIconChangeFailed = Notification.Name("topia.icon.change.failed")
}

private struct ReceptacleAppIconTile: View {
    var choice: ReceptacleAppIconChoice

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: choice.previewColors,
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .overlay {
                    Image(systemName: "house.and.flag.fill")
                        .font(.system(size: 28, weight: .black, design: .rounded))
                        .foregroundStyle(.white)
                        .shadow(color: .black.opacity(0.22), radius: 5, y: 2)
                }
                .frame(width: 62, height: 62)

            VStack(alignment: .leading, spacing: 2) {
                Text(choice.displayName)
                    .font(.caption.weight(.black))
                    .lineLimit(1)
                    .minimumScaleFactor(0.76)
                Text(choice.subtitle)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.76)
            }
        }
        .frame(maxWidth: .infinity, minHeight: 122, alignment: .leading)
        .padding(12)
        .background(Color.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.06), lineWidth: 1)
        }
    }
}

private struct AppInfoTile: View {
    var title: String
    var value: String
    var systemImage: String

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: systemImage)
                .font(.headline.weight(.black))
                .foregroundStyle(Color.accentColor)
                .frame(width: 34, height: 34)
                .background(Color.accentColor.opacity(0.10), in: Circle())

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Text(value)
                    .font(.subheadline.weight(.black))
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, minHeight: 58, alignment: .leading)
        .padding(10)
        .background(Color.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

private struct ImportReviewSheet: View {
    @Environment(\.dismiss) private var dismiss
    var summary: AppArchiveSummary
    var merge: () -> Void
    var cancel: () -> Void

    var body: some View {
        NavigationStack {
            ScrollView(.vertical) {
                VStack(alignment: .leading, spacing: CommandCenterMetrics.sectionSpacing) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Review Import")
                            .font(.system(.largeTitle, design: .rounded).weight(.black))
                        Text("This archive will merge into the current local database. Matching IDs update; unique records are added.")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.secondary)
                    }
                    .padding(14)
                    .commandCardSurface(page: .settings, applyOverlay: true)

                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 136), spacing: 10)], spacing: 10) {
                        StatTile(title: "Records", value: summary.totalRecords, systemImage: "square.stack.3d.up")
                        StatTile(title: "Notes", value: summary.notes, systemImage: "note.text")
                        StatTile(title: "Documents", value: summary.documents, systemImage: "doc.text")
                        StatTile(title: "Contacts", value: summary.contacts, systemImage: "person.crop.circle")
                        StatTile(title: "Applications", value: summary.applications, systemImage: "building.columns")
                        StatTile(title: "Mood", value: summary.moodEntries, systemImage: "gauge.with.dots.needle.bottom.50percent")
                        StatTile(title: "Nouns", value: summary.nouns, systemImage: "shippingbox")
                        StatTile(title: "Reports", value: summary.reports, systemImage: "doc.text.magnifyingglass")
                        StatTile(title: "Links", value: summary.links, systemImage: "link")
                        StatTile(title: "Attachments", value: summary.attachments, systemImage: "paperclip")
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        Label("Merge behavior", systemImage: "arrow.triangle.merge")
                            .font(.headline.bold())
                        Text("Selective per-item import is planned; this version imports the whole reviewed archive as a safe merge and does not erase existing local data.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .padding(14)
                    .commandCardSurface(page: .settings, applyOverlay: true)

                    Button {
                        merge()
                        dismiss()
                    } label: {
                        Label("Merge reviewed archive", systemImage: "tray.and.arrow.down.fill")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                }
                .padding(18)
                .frame(maxWidth: 720, alignment: .leading)
                .frame(maxWidth: .infinity, alignment: .top)
            }
            .scrollClipDisabled(false)
            .commandFormBackground()
            .navigationTitle("Import")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        cancel()
                        dismiss()
                    }
                }
            }
        }
    }
}

private struct StatTile: View {
    var title: String
    var value: Int
    var systemImage: String

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Image(systemName: systemImage)
                .font(.headline.weight(.semibold))
                .foregroundStyle(Color.accentColor)

            Text("\(value)")
                .font(.system(.title, design: .rounded).weight(.black))

            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.72)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(minHeight: 96)
        .padding(12)
        .background(Color.accentColor.opacity(0.08), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

private struct GoalStat: Identifiable {
    var key: String
    var title: String
    var value: Int
    var color: Color

    var id: String { key }
}

private struct GameModeSettingsPanel: View {
    @AppStorage("gameModeEnabled") private var gameModeEnabled = false
    var stats: [GoalStat]
    var xp: Int

    var body: some View {
        Toggle("Game Mode", isOn: $gameModeEnabled)

        if gameModeEnabled {
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("Total XP")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text("\(xp)")
                            .font(.headline.monospacedDigit().bold())
                    }
                    ProgressView(value: Double(min(xp, max(nextXPGoal, 1))), total: Double(max(nextXPGoal, 1)))
                        .tint(.green)
                }
                .padding(12)
                .background(Color.green.opacity(0.10), in: RoundedRectangle(cornerRadius: 16, style: .continuous))

                ForEach(stats) { stat in
                    GoalProgressRow(stat: stat)
                }
            }
            .transition(.opacity.combined(with: .move(edge: .top)))
        } else {
            Text("Optional, self-defined goals. No streak penalties, no shame mechanics.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private var nextXPGoal: Int {
        max(((xp / 10) + 1) * 10, 10)
    }
}

private struct GoalProgressRow: View {
    var stat: GoalStat
    @AppStorage private var storedGoal: Int

    init(stat: GoalStat) {
        self.stat = stat
        _storedGoal = AppStorage(wrappedValue: 10, "goal.\(stat.key)")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(stat.title)
                    .font(.caption.weight(.bold))
                Spacer()
                Text("\(stat.value)/\(max(storedGoal, 1))")
                    .font(.caption.monospacedDigit().weight(.semibold))
                    .foregroundStyle(.secondary)
            }

            ProgressView(value: Double(min(stat.value, max(storedGoal, 1))), total: Double(max(storedGoal, 1)))
                .tint(stat.color)

            Stepper("Goal \(max(storedGoal, 1))", value: $storedGoal, in: 1...999)
                .font(.caption)
                .commandSelectionHaptic(trigger: storedGoal)
        }
    }
}

private struct SaveLogView: View {
    @EnvironmentObject private var model: AppModel
    @State private var showClearConfirmation = false

    var body: some View {
        List {
            Section {
                if model.saveEvents.isEmpty {
                    EmptyStateView(
                        title: "No saves logged yet",
                        message: "Every create, save, link, archive, export, and delete action will appear here.",
                        systemImage: "list.bullet.rectangle.portrait"
                    )
                    .listRowBackground(Color.clear)
                } else {
                    ForEach(model.saveEvents) { event in
                        SaveEventRow(event: event)
                            .listRowInsets(CommandCenterMetrics.listRowInsets)
                    }
                }
            } header: {
                Text("Local Save Log")
            } footer: {
                Text("This log is stored locally with the app data. It is for diagnostics and confidence checks.")
            }
        }
        .commandGroupedList()
        .navigationTitle("Save Log")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Clear", role: .destructive) {
                    showClearConfirmation = true
                }
                .disabled(model.saveEvents.isEmpty)
            }
        }
        .confirmationDialog("Clear save log?", isPresented: $showClearConfirmation, titleVisibility: .visible) {
            Button("Clear Log", role: .destructive) {
                model.clearSaveLog()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This clears only the diagnostic save history. Your notes, binder records, links, and attachments stay intact.")
        }
    }
}

private struct SaveEventRow: View {
    var event: SaveEvent

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack {
                Text(event.action)
                    .font(.subheadline.weight(.semibold))
                Spacer()
                Text(event.createdAt.compactStamp)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            if !event.detail.isEmpty {
                Text(event.detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }

            if let entity = event.entity {
                Label(entity.kind.displayName, systemImage: "link")
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(Color.accentColor)
            }
        }
        .padding(.vertical, 5)
    }
}
