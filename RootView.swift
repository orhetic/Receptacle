import SwiftUI

struct RootView: View {
    @EnvironmentObject private var model: AppModel
    @AppStorage("appLockEnabled") private var appLockEnabled = false
    @AppStorage("commandCenterTheme") private var themeRaw = AppTheme.appleBasic.rawValue
    @AppStorage("commandCenterAppearance") private var appearanceRaw = AppAppearanceMode.system.rawValue
    @AppStorage("topiaWhatsNewSeenVersion") private var whatsNewSeenVersion = ""
    @State private var unlocked = false
    @State private var showWhatsNew = false

    private static let whatsNewVersion = "2026.05.09-production-ready"

    private var theme: AppTheme {
        AppTheme(rawValue: themeRaw) ?? .appleBasic
    }

    private var appearance: AppAppearanceMode {
        AppAppearanceMode(rawValue: appearanceRaw) ?? .system
    }

    var body: some View {
        Group {
            if appLockEnabled && !unlocked {
                LockScreenView {
                    Task {
                        unlocked = await model.appLockService.authenticate()
                    }
                }
            } else {
                unlockedContent
            }
        }
        .tint(theme.accentColor)
        .preferredColorScheme(appearance.preferredColorScheme)
        .overlay(alignment: .bottom) {
            if let feedback = model.saveFeedback {
                SaveFeedbackToast(feedback: feedback)
                    .padding(.horizontal, 18)
                    .padding(.bottom, 82)
                    .transition(.move(edge: .bottom).combined(with: .opacity).combined(with: .scale(scale: 0.96)))
            }
        }
        .animation(.spring(response: 0.42, dampingFraction: 0.82), value: model.saveFeedback?.id)
        .onChange(of: model.saveFeedback?.id) { _, _ in
            guard model.saveFeedback != nil else { return }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.15) {
                model.clearSaveFeedback()
            }
        }
        .task {
            if appLockEnabled {
                unlocked = await model.appLockService.authenticate()
            } else {
                unlocked = true
            }
            presentWhatsNewIfNeeded()
        }
        .onChange(of: appLockEnabled) { _, enabled in
            unlocked = !enabled
            presentWhatsNewIfNeeded()
        }
        .onChange(of: unlocked) { _, _ in
            presentWhatsNewIfNeeded()
        }
        .alert("Receptacle", isPresented: Binding(
            get: { model.errorMessage != nil },
            set: { if !$0 { model.errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(model.errorMessage ?? "")
        }
        .sheet(isPresented: $showWhatsNew) {
            ReceptacleWhatsNewView(version: Self.whatsNewVersion) {
                whatsNewSeenVersion = Self.whatsNewVersion
                showWhatsNew = false
            }
        }
    }

    private func presentWhatsNewIfNeeded() {
        guard unlocked, whatsNewSeenVersion != Self.whatsNewVersion else { return }
        showWhatsNew = true
    }

    @ViewBuilder
    private var unlockedContent: some View {
        if #available(iOS 18.0, *) {
            TabView {
                Tab("Cards", systemImage: "rectangle.stack") {
                    FieldNotesView()
                }

                Tab("Mood", systemImage: "gauge.with.dots.needle.bottom.50percent") {
                    MoodView()
                }

                Tab("Survival Binder", systemImage: "folder.badge.person.crop") {
                    SurvivalBinderView()
                }

                Tab("Graph", systemImage: "point.3.connected.trianglepath.dotted") {
                    GraphView()
                }

                Tab("Settings", systemImage: "gearshape") {
                    SettingsView()
                }
            }
            .tabViewStyle(.sidebarAdaptable)
        } else {
            TabView {
                FieldNotesView()
                    .tabItem {
                        Label("Cards", systemImage: "rectangle.stack")
                    }

                MoodView()
                    .tabItem {
                        Label("Mood", systemImage: "gauge.with.dots.needle.bottom.50percent")
                    }

                SurvivalBinderView()
                    .tabItem {
                        Label("Survival Binder", systemImage: "folder.badge.person.crop")
                    }

                GraphView()
                    .tabItem {
                        Label("Graph", systemImage: "point.3.connected.trianglepath.dotted")
                    }

                SettingsView()
                    .tabItem {
                        Label("Settings", systemImage: "gearshape")
                    }
            }
        }
    }
}

private struct ReceptacleWhatsNewView: View {
    @AppStorage("commandCenterTheme") private var themeRaw = AppTheme.appleBasic.rawValue
    var version: String
    var dismiss: () -> Void

    private var theme: AppTheme {
        AppTheme(rawValue: themeRaw) ?? .appleBasic
    }

    private let highlights: [(String, String, String)] = [
        ("Experimental editor", "keyboard.badge.eye", "The block widget now edits the selected block, inserts nearby, keeps a translucent surface, and dismisses the keyboard from the check control."),
        ("Slash and block parsing", "text.badge.plus", "Notes and report blocks share slash command normalization for headings, tasks, quotes, links, dividers, claims, evidence, sources, and fields."),
        ("Universal links", "link.badge.plus", "Linked rows open the linked item by default, edit relationships from the context menu, and guard against unsaved source records."),
        ("Unified actions", "slider.horizontal.3", "Cards, Binder records, Mood, Search, Nouns, and Reports share multi-select actions, mutation feedback, archive/delete, task, reminder, copy, and wikilink paths."),
        ("Layout polish", "rectangle.compress.vertical", "Headers, action bars, Settings, Mood, Binder, Nouns, and Reports were tightened to avoid drift, crowding, and wrapped button labels."),
        ("Update log", "list.bullet.clipboard", "This build includes an implementation ledger so the pass is auditable rather than vibes-based.")
    ]

    private let detailRows = [
        "Compact dock respects safe area and keyboard padding.",
        "Selected blocks show handles, insert, duplicate, delete, move, and style affordances.",
        "Unselected blocks stay visually quieter.",
        "The check control saves when available and dismisses the keyboard.",
        "Wikilinks copy as [[Title]] from shared entity summaries.",
        "Add Link sheets no longer create orphan relationships for unsaved drafts.",
        "Task and reminder creation now share the same owner/target behavior.",
        "Archive and delete actions are routed through the same cleanup-aware model methods.",
        "Report and noun editors rely on the shared experimental widget instead of a second keyboard toolbar.",
        "The first-open splash is versioned so this update appears once after install."
    ]

    var body: some View {
        NavigationStack {
            ScrollView(.vertical) {
                VStack(alignment: .leading, spacing: 18) {
                    VStack(alignment: .leading, spacing: 14) {
                        HStack(alignment: .center, spacing: 12) {
                            Image(systemName: "sparkles.rectangle.stack.fill")
                                .font(.system(size: 34, weight: .black))
                                .foregroundStyle(theme.accentColor)
                                .frame(width: 62, height: 62)
                                .background(theme.accentColor.opacity(0.12), in: Circle())

                            VStack(alignment: .leading, spacing: 4) {
                                Text("Receptacle Update")
                                    .font(.system(.largeTitle, design: .rounded).weight(.black))
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.72)
                                Text("Linked knowledge cards, steadier editors, and calmer polish.")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(.secondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }

                        HStack(spacing: 10) {
                            UpdateMetric(value: "Now", title: "current build", systemImage: "checklist")
                            UpdateMetric(value: "1", title: "shared action path", systemImage: "arrow.triangle.branch")
                            UpdateMetric(value: "0", title: "auto network fetches", systemImage: "network.badge.shield.half.filled")
                        }
                    }
                    .commandCardSurface(padding: 18)

                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 220), spacing: 12)], spacing: 12) {
                        ForEach(highlights, id: \.0) { item in
                            UpdateHighlightCard(title: item.0, systemImage: item.1, bodyText: item.2, tint: theme.accentColor)
                        }
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        Label("Refinement notes", systemImage: "wrench.and.screwdriver")
                            .font(.headline.weight(.black))
                        ForEach(detailRows, id: \.self) { row in
                            Label(row, systemImage: "checkmark.circle.fill")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.primary, theme.accentColor)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .commandCardSurface(padding: 16)
                }
                .padding(18)
                .frame(maxWidth: 760, alignment: .leading)
                .frame(maxWidth: .infinity, alignment: .top)
            }
            .commandPageBackground()
            .navigationTitle("What's New")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Start") {
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
            }
        }
        .presentationDetents([.large])
    }
}

private struct UpdateMetric: View {
    var value: String
    var title: String
    var systemImage: String

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            Image(systemName: systemImage)
                .font(.caption.weight(.black))
                .foregroundStyle(Color.accentColor)
            Text(value)
                .font(.system(.title3, design: .rounded).weight(.black))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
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

private struct UpdateHighlightCard: View {
    var title: String
    var systemImage: String
    var bodyText: String
    var tint: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Image(systemName: systemImage)
                .font(.title3.weight(.black))
                .foregroundStyle(tint)
            Text(title)
                .font(.headline.weight(.black))
                .lineLimit(1)
                .minimumScaleFactor(0.76)
            Text(bodyText)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, minHeight: 148, alignment: .topLeading)
        .commandCardSurface(padding: 14)
    }
}

private struct SaveFeedbackToast: View {
    var feedback: SaveFeedback

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: feedback.systemImage)
                .font(.title3.weight(.semibold))
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(.green)
                .frame(width: 32, height: 32)

            VStack(alignment: .leading, spacing: 2) {
                Text(feedback.title)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                if !feedback.detail.isEmpty {
                    Text(feedback.detail)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }

            Spacer(minLength: 0)
        }
        .commandCardSurface(padding: 14)
        .frame(maxWidth: 520)
        .accessibilityElement(children: .combine)
    }
}

private struct LockScreenView: View {
    var unlock: () -> Void

    var body: some View {
        VStack(spacing: CommandCenterMetrics.sectionSpacing) {
            Image(systemName: "lock.shield")
                .font(.system(size: 52))
                .foregroundStyle(Color.accentColor)

            VStack(spacing: CommandCenterMetrics.rowSpacing) {
                Text("Receptacle")
                    .font(.title2.bold())
                Text("Unlock your private offline card, proof, and things system.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }

            Button(action: unlock) {
                Label("Unlock", systemImage: "faceid")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
        }
        .padding(32)
        .frame(maxWidth: 420)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.systemGroupedBackground))
    }
}
