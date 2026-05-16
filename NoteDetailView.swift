import SwiftUI
import UIKit

struct NoteDetailView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var model: AppModel
    @AppStorage("commandCenterItemViewMode") private var itemViewModeRaw = ItemViewMode.fancy.rawValue
    @State private var draft: FieldNote
    @State private var original: FieldNote
    @State private var generatedText: GeneratedText?
    @State private var markdownURL: URL?
    @State private var viewMode: DetailViewMode = .view
    @State private var showUnsavedConfirmation = false

    init(note: FieldNote) {
        _draft = State(initialValue: note)
        _original = State(initialValue: note)
    }

    private var itemViewMode: ItemViewMode {
        ItemViewMode(rawValue: itemViewModeRaw) ?? .fancy
    }

    var body: some View {
        content
            .commandFormBackground()
            .navigationTitle("Receptacle Card")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") {
                        close()
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Save") {
                        saveDraft()
                    }
                    .disabled(!hasUnsavedChanges)
                }
            }
            .interactiveDismissDisabled(hasUnsavedChanges)
            .confirmationDialog("Save changes before closing?", isPresented: $showUnsavedConfirmation, titleVisibility: .visible) {
                Button("Save Changes") {
                    saveDraft()
                    dismiss()
                }
                Button("Discard Changes", role: .destructive) {
                    dismiss()
                }
                Button("Keep Editing", role: .cancel) {}
            } message: {
                Text("This note has edits that have not been saved yet.")
            }
            .sheet(item: $generatedText) { text in
                NavigationStack {
                    Form {
                        Section(text.title) {
                            Text(text.body)
                                .textSelection(.enabled)
                                .padding(.vertical, 4)
                        }
                    }
                    .commandFormBackground()
                    .navigationTitle(text.title)
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("Close") {
                                generatedText = nil
                            }
                        }
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Save as Note") {
                                model.saveGeneratedNote(title: text.title, body: text.body, tags: text.tags)
                                generatedText = nil
                            }
                        }
                    }
                }
            }
    }

    @ViewBuilder
    private var content: some View {
        switch itemViewMode {
        case .plain:
            editForm
        case .fancy:
            VStack(spacing: 0) {
                Picker("Mode", selection: $viewMode) {
                    ForEach(DetailViewMode.allCases) { mode in
                        Text(mode.rawValue).tag(mode)
                    }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(.bar)

                if viewMode == .view {
                    NoteFancyReadView(note: draft)
                } else {
                    editForm
                }
            }
        case .merged:
            NoteMergedEditor(note: $draft, save: saveDraft)
        case .experimental:
            NoteExperimentalEditor(note: $draft, save: saveDraft)
        }
    }

    private var editForm: some View {
        Form {
            Section("Note") {
                TextField("Title", text: $draft.title)
                TextEditor(text: $draft.body)
                    .frame(minHeight: 220)
                WordCountLine(text: draft.body)
                    .allowsHitTesting(false)
                BlockEditorBasics(text: $draft.body)
                TextField("Tags", text: Binding(
                    get: { draft.tags.joined(separator: ", ") },
                    set: { draft.tags = AppModel.parseTags($0) }
                ))
                Toggle("Pinned", isOn: $draft.isPinned)
                Toggle("Urgent", isOn: $draft.isUrgent)
                Toggle("Unresolved follow-up", isOn: $draft.followUpRequired)
                TextField("Manual location", text: $draft.location)
                TextField("Mood / urgency marker", text: $draft.mood)
            }

            Section("Context") {
                LabeledContent("Captured", value: draft.createdAt.compactStamp)
                LabeledContent("Updated", value: draft.updatedAt.compactStamp)
                if let kind = draft.linkedBinderKind {
                    LabeledContent("Binder link", value: kind.displayName)
                }
            }

            let noteAttachments = model.attachments(for: draft.id)
            if !noteAttachments.isEmpty {
                Section("Attachments") {
                    AttachmentGallery(attachments: noteAttachments) { attachment in
                        model.fileURL(for: attachment)
                    }
                }
            }

            LinkedItemsSection(entity: model.entity(for: draft))

            Section("Card Network") {
                NoteZettelPanel(note: $draft)
            }

            ItemPresentationControls(entity: model.entity(for: draft))

            Section("Turn this into...") {
                ForEach(BinderKind.allCases) { kind in
                    Button {
                        model.promote(note: draft, to: kind)
                        if let refreshed = model.notes.first(where: { $0.id == draft.id }) {
                            draft = refreshed
                        }
                    } label: {
                        Label(kind.displayName, systemImage: icon(for: kind))
                    }
                }

                Button {
                    model.convertToChecklist(note: draft)
                    if let refreshed = model.notes.first(where: { $0.id == draft.id }) {
                        draft = refreshed
                    }
                } label: {
                    Label("Checklist", systemImage: "checklist")
                }
            }

            if !draft.checklistItems.isEmpty {
                Section("Checklist") {
                    ForEach(draft.checklistItems) { item in
                        Toggle(item.title, isOn: Binding(
                            get: { item.isDone },
                            set: { isDone in
                                model.updateChecklist(note: draft, item: item, isDone: isDone)
                                if let refreshed = model.notes.first(where: { $0.id == draft.id }) {
                                    draft = refreshed
                                }
                            }
                        ))
                    }
                }
            }

            Section("Local assist") {
                Button {
                    generatedText = GeneratedText(title: "Formal Summary", body: model.formalSummary(for: draft), tags: ["formal-summary"])
                } label: {
                    Label("Make formal", systemImage: "text.alignleft")
                }

                Button {
                    generatedText = GeneratedText(title: "Call Script", body: model.callScript(for: draft), tags: ["call-script"])
                } label: {
                    Label("Draft call script", systemImage: "phone.arrow.up.right")
                }

                Button {
                    let suggestions = model.suggestedTags(for: draft.body)
                    draft.tags = Array(NSOrderedSet(array: draft.tags + suggestions)) as? [String] ?? draft.tags + suggestions
                } label: {
                    Label("Suggest tags", systemImage: "sparkles")
                }
            }

            Section("Export") {
                Button {
                    markdownURL = writeMarkdown(for: draft)
                } label: {
                    Label("Prepare Markdown", systemImage: "doc.plaintext")
                }

                if let markdownURL {
                    ShareLink(item: markdownURL) {
                        Label("Share Markdown", systemImage: "square.and.arrow.up")
                    }
                }
            }
        }
    }

    private var hasUnsavedChanges: Bool {
        draft != original
    }

    private func close() {
        if hasUnsavedChanges {
            showUnsavedConfirmation = true
        } else {
            dismiss()
        }
    }

    private func saveDraft() {
        UIApplication.dismissActiveKeyboard()
        model.updateNote(draft)
        if let refreshed = model.notes.first(where: { $0.id == draft.id }) {
            draft = refreshed
            original = refreshed
        } else {
            original = draft
        }
    }

    private func icon(for kind: BinderKind) -> String {
        switch kind {
        case .document: return "doc.text"
        case .contact: return "person.crop.circle"
        case .benefitApplication: return "building.columns"
        case .appointment: return "calendar"
        case .dailyLog: return "calendar.day.timeline.left"
        case .emergencyCard: return "cross.case"
        }
    }

    private func writeMarkdown(for note: FieldNote) -> URL? {
        let directory = model.store.directory.appendingPathComponent("Exports", isDirectory: true)
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let url = directory.appendingPathComponent("\(note.displayTitle.replacingOccurrences(of: "/", with: "-")).md")
        let markdown = """
        # \(note.displayTitle)

        Captured: \(note.createdAt.compactStamp)
        Updated: \(note.updatedAt.compactStamp)
        Tags: \(note.tags.joined(separator: ", "))

        \(note.body)
        """
        try? markdown.write(to: url, atomically: true, encoding: .utf8)
        return url
    }
}

private enum DetailViewMode: String, CaseIterable, Identifiable {
    case view = "View"
    case edit = "Edit"

    var id: String { rawValue }
}

private struct NoteFancyReadView: View {
    @EnvironmentObject private var model: AppModel
    @AppStorage("commandCenterTheme") private var themeRaw = AppTheme.appleBasic.rawValue
    var note: FieldNote
    @State private var selectedEntity: EntityReference?

    private var entity: EntityReference {
        model.entity(for: note)
    }

    private var style: ItemDisplayStyle {
        model.displayStyle(for: entity)
    }

    private var theme: AppTheme {
        AppTheme(rawValue: themeRaw) ?? .appleBasic
    }

    private var attachments: [NoteAttachment] {
        model.attachments(for: note.id)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                header

                VStack(alignment: .leading, spacing: 10) {
                    Text(note.body.isEmpty ? "No body text." : note.body)
                        .font(.body)
                        .textSelection(.enabled)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .commandCardSurface()

                metadataCard

                if !attachments.isEmpty {
                    VStack(alignment: .leading, spacing: 12) {
                        Label("Attachments", systemImage: CommandCenterIcon.attachment.rawValue)
                            .font(.headline.weight(.bold))
                        AttachmentGallery(attachments: attachments) { attachment in
                            model.fileURL(for: attachment)
                        }
                    }
                    .commandCardSurface()
                }

                linkPreviewCard
                NoteZettelPanel(note: .constant(note))
                    .commandCardSurface()
            }
            .padding(18)
        }
        .background(background)
        .sheet(item: $selectedEntity) { entity in
            BinderEntityEditor(entity: entity)
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 14) {
                Image(systemName: model.systemImageName(for: entity))
                    .font(.title2.weight(.bold))
                    .frame(width: 52, height: 52)
                    .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))

                VStack(alignment: .leading, spacing: 6) {
                    StyledRecordTitle(text: note.displayTitle, style: style, font: .title2.weight(.bold))
                        .lineLimit(3)
                    HStack(spacing: 8) {
                        Text(note.createdAt.compactStamp)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                        ZettelRolePill(role: note.zettelAnalysis.role, compact: true)
                    }
                }

                Spacer(minLength: 0)
            }

            TagChipsView(tags: note.tags)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .background(headerBackground, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .strokeBorder(.white.opacity(0.18), lineWidth: 0.7)
        }
    }

    private var metadataCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("Signals", systemImage: "info.circle")
                .font(.headline.weight(.bold))
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 10) { metadataPills }
                VStack(alignment: .leading, spacing: 10) { metadataPills }
            }
        }
        .commandCardSurface()
    }

    @ViewBuilder
    private var metadataPills: some View {
        MetadataPill(text: note.updatedAt.compactStamp, systemImage: "clock.arrow.circlepath")
        if note.isPinned {
            MetadataPill(text: "Pinned", systemImage: CommandCenterIcon.pin.rawValue, color: .accentColor)
        }
        if note.isUrgent {
            MetadataPill(text: "Urgent", systemImage: CommandCenterIcon.urgent.rawValue, color: .orange)
        }
        if note.followUpRequired {
            MetadataPill(text: "Follow-up", systemImage: CommandCenterIcon.followUp.rawValue, color: .orange)
        }
    }

    private var linkPreviewCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Linked Items", systemImage: "link")
                .font(.headline.weight(.bold))
            let links = model.linkedSummaries(for: entity)
            if links.isEmpty {
                Text("No linked records yet.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(links, id: \.0.id) { link, summary in
                    Button {
                        CommandCenterHaptics.shared.selection()
                        selectedEntity = summary.reference
                    } label: {
                        HStack(spacing: 10) {
                            EntityIconBadge(systemImage: summary.systemImageName, tint: summary.reference.kind.tintColor, size: 30)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(summary.title)
                                    .font(.subheadline.weight(.semibold))
                                    .lineLimit(1)
                                Text(link.source == entity ? "Current item -> linked item" : "Linked item -> current item")
                                    .font(.caption2.weight(.bold))
                                    .foregroundStyle(Color.accentColor)
                            }
                            Spacer()
                            Text(link.relationship.rawValue)
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)
                        }
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Open linked item \(summary.title)")
                }
            }
        }
        .commandCardSurface()
    }

    private var background: some ShapeStyle {
        AnyShapeStyle(theme.backgroundStyle)
    }

    private var headerBackground: some ShapeStyle {
        AnyShapeStyle(
            LinearGradient(
                colors: [
                    theme.selectionTint.opacity(0.34),
                    theme.secondaryAccent.opacity(0.22),
                    Color(.secondarySystemGroupedBackground).opacity(0.74)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
    }
}

private struct NoteMergedEditor: View {
    @Binding var note: FieldNote
    var save: () -> Void
    @State private var tagText = ""

    var body: some View {
        CraftCardEditor(
            note: $note,
            tagText: $tagText,
            modeTitle: "Merged Card",
            experimentalChrome: false,
            save: {
                note.tags = AppModel.parseTags(tagText)
                save()
            }
        )
        .navigationTitle("Merged Card")
        .onAppear {
            tagText = note.tags.joined(separator: ", ")
        }
    }
}

private struct NoteExperimentalEditor: View {
    @Binding var note: FieldNote
    var save: () -> Void
    @State private var tagText = ""

    var body: some View {
        CraftCardEditor(
            note: $note,
            tagText: $tagText,
            modeTitle: "Experimental Card",
            experimentalChrome: true,
            save: {
                note.tags = AppModel.parseTags(tagText)
                save()
            }
        )
        .navigationTitle("Experimental Card")
        .onAppear {
            tagText = note.tags.joined(separator: ", ")
        }
    }
}

private struct CraftCardEditor: View {
    @EnvironmentObject private var model: AppModel
    @AppStorage("commandCenterTheme") private var themeRaw = AppTheme.appleBasic.rawValue
    @Binding var note: FieldNote
    @Binding var tagText: String
    var modeTitle: String
    var experimentalChrome: Bool
    var save: () -> Void
    @State private var selectedLineIndex = 0
    @State private var selectedLineIndexes: Set<Int> = [0]
    @State private var copiedFormat = ""
    @State private var showStylePanel = false
    @State private var showLinkSheet = false
    @State private var dockSize: TextEditingWidgetSize = .medium

    private var theme: AppTheme {
        AppTheme(rawValue: themeRaw) ?? .appleBasic
    }

    private var lines: [String] {
        editorBlocks.map(\.rawText)
    }

    private var editorBlocks: [EditorBlock] {
        EditorBlock.parse(note.body)
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    header
                    documentEditor
                    metadataStrip
                    NoteZettelPanel(note: $note)
                        .commandDocumentSurface()
                }
                .padding(.horizontal, 18)
                .padding(.top, 18)
                .padding(.bottom, dockSize == .large ? 224 : 118)
            }
            .background {
                Rectangle()
                    .fill(theme.backgroundStyle)
                    .ignoresSafeArea()
                if experimentalChrome {
                    LinearGradient(
                        colors: [theme.selectionTint.opacity(0.16), .clear, theme.secondaryAccent.opacity(0.12)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                    .ignoresSafeArea()
                }
            }

            CompactEditorDock(
                size: $dockSize,
                canPasteFormat: !copiedFormat.isEmpty,
                makeBold: { wrapSelectedLine(prefix: "**", suffix: "**") },
                makeItalic: { wrapSelectedLine(prefix: "*", suffix: "*") },
                makeStrike: { wrapSelectedLine(prefix: "~~", suffix: "~~") },
                copyFormat: { copiedFormat = formatPrefix(for: selectedLine) },
                pasteFormat: { applyCopiedFormat() },
                showStyle: { showStylePanel = true },
                showLink: openLinkSheet,
                makeTask: {
                    prefixSelectedLine("- [ ] ")
                    UIApplication.dismissActiveKeyboard()
                },
                save: save,
                insert: insertBlock(_:)
            )
            .padding(.horizontal, 18)
            .padding(.bottom, 12)
        }
        .sheet(isPresented: $showStylePanel) {
            CraftStylePanel(note: $note, tagText: $tagText)
                .presentationDetents([.medium, .large])
        }
        .sheet(isPresented: $showLinkSheet) {
            AddLinkSheet(source: model.entity(for: note), title: "Link this card")
                .interactiveDismissDisabled(false)
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .center, spacing: 10) {
                ZettelRolePill(role: note.zettelAnalysis.role, compact: true)
                MetadataPill(text: modeTitle, systemImage: experimentalChrome ? "sparkles" : "rectangle.stack", color: theme.selectionTint)
                Spacer(minLength: 0)
                Menu {
                    Toggle("Pinned", isOn: $note.isPinned)
                    Toggle("Urgent", isOn: $note.isUrgent)
                    Toggle("Follow-up", isOn: $note.followUpRequired)
                    Button("Link Card", systemImage: "link.badge.plus") { openLinkSheet() }
                    Button("Card Style", systemImage: "paintbrush") { showStylePanel = true }
                    Button("Save", systemImage: "checkmark.circle.fill", action: save)
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.headline.weight(.black))
                        .frame(width: 42, height: 42)
                }
                .buttonStyle(.plain)
                .background(.thinMaterial, in: Circle())
                .accessibilityLabel("Card actions")
            }

            TextField("Card title", text: $note.title, axis: .vertical)
                .font(.system(.largeTitle, design: .rounded).weight(.black))
                .lineLimit(1...3)
                .textFieldStyle(.plain)

            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) { stateChips }
                VStack(alignment: .leading, spacing: 8) { stateChips }
            }
            .font(.caption.weight(.black))
        }
        .commandDocumentSurface(padding: 20)
    }

    @ViewBuilder
    private var stateChips: some View {
        Label(note.isPinned ? "Pinned" : "Unpinned", systemImage: note.isPinned ? "pin.fill" : "pin")
            .foregroundStyle(note.isPinned ? theme.selectionTint : .secondary)
        Label(note.isUrgent ? "Urgent" : "Normal", systemImage: note.isUrgent ? "exclamationmark.triangle.fill" : "circle")
            .foregroundStyle(note.isUrgent ? .orange : .secondary)
        Label(note.followUpRequired ? "Follow-up" : "No follow-up", systemImage: note.followUpRequired ? "arrow.uturn.forward.circle.fill" : "checkmark.circle")
            .foregroundStyle(note.followUpRequired ? .orange : .secondary)
    }

    private var documentEditor: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(editorBlocks) { block in
                CraftBlockRow(
                    block: block,
                    text: binding(for: block.index),
                    isSelected: selectedLineIndexes.contains(block.index),
                    select: { toggleSelection(block.index) },
                    moveUp: { moveLine(at: block.index, offset: -1) },
                    moveDown: { moveLine(at: block.index, offset: 1) },
                    duplicate: { duplicateLine(at: block.index) },
                    delete: { deleteLine(at: block.index) },
                    insertBelow: { insertBlock(.paragraph, after: block.index) },
                    dragPayload: dragPayload(for: block.index),
                    droppedOn: { source in moveLines(from: source, to: block.index) }
                )
            }
        }
        .commandDocumentSurface(padding: 12)
    }

    private var metadataStrip: some View {
        VStack(alignment: .leading, spacing: 12) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 10) { metrics }
                VStack(alignment: .leading, spacing: 10) { metrics }
            }
            TextField("Tags", text: $tagText)
                .textInputAutocapitalization(.never)
                .textFieldStyle(.plain)
                .font(.headline)
                .padding(.vertical, 4)
            TagChipsView(tags: AppModel.parseTags(tagText))
            HStack(spacing: 10) {
                TextField("Location", text: $note.location)
                    .textFieldStyle(.plain)
                Divider().frame(height: 20)
                TextField("Mood / urgency", text: $note.mood)
                    .textFieldStyle(.plain)
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(.secondary)
        }
        .commandDocumentSurface()
    }

    @ViewBuilder
    private var metrics: some View {
        WordCountLine(text: note.body)
        MetadataPill(text: "\(note.zettelAnalysis.blockCount) blocks", systemImage: "square.stack.3d.up")
        MetadataPill(text: "\(note.zettelAnalysis.wikilinks.count) links", systemImage: "link", color: theme.selectionTint)
    }

    private var selectedLine: String {
        guard lines.indices.contains(selectedLineIndex) else { return "" }
        return lines[selectedLineIndex]
    }

    private var selectedIndexes: [Int] {
        let valid = selectedLineIndexes.filter { lines.indices.contains($0) }.sorted()
        return valid.isEmpty && lines.indices.contains(selectedLineIndex) ? [selectedLineIndex] : valid
    }

    private func toggleSelection(_ index: Int) {
        selectedLineIndex = index
        if selectedLineIndexes.contains(index), selectedLineIndexes.count > 1 {
            selectedLineIndexes.remove(index)
        } else {
            selectedLineIndexes.insert(index)
        }
    }

    private func openLinkSheet() {
        note.tags = AppModel.parseTags(tagText)
        save()
        showLinkSheet = true
    }

    private func binding(for index: Int) -> Binding<String> {
        Binding(
            get: { lines.indices.contains(index) ? lines[index] : "" },
            set: { newValue in
                var updated = lines
                guard updated.indices.contains(index) else { return }
                updated[index] = EditorBlock.normalizeSlashCommand(newValue)
                note.body = updated.joined(separator: "\n")
            }
        )
    }

    private func insertBlock(_ kind: KnowledgeBlockKind) {
        insertBlock(kind, after: selectedLineIndex)
    }

    private func insertBlock(_ kind: KnowledgeBlockKind, after index: Int) {
        var updated = lines
        let destination = min(index + 1, updated.count)
        updated.insert(EditorBlock.snippet(for: kind), at: destination)
        selectedLineIndex = destination
        selectedLineIndexes = [destination]
        note.body = updated.joined(separator: "\n")
    }

    private func wrapSelectedLine(prefix: String, suffix: String) {
        var updated = lines
        for index in selectedIndexes where updated.indices.contains(index) {
            let trimmed = updated[index].trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.hasPrefix(prefix), trimmed.hasSuffix(suffix), trimmed.count >= prefix.count + suffix.count {
                updated[index] = String(trimmed.dropFirst(prefix.count).dropLast(suffix.count))
            } else {
                updated[index] = prefix + updated[index] + suffix
            }
        }
        note.body = updated.joined(separator: "\n")
    }

    private func prefixSelectedLine(_ prefix: String) {
        var updated = lines
        for index in selectedIndexes where updated.indices.contains(index) {
            if !updated[index].trimmingCharacters(in: .whitespaces).hasPrefix(prefix.trimmingCharacters(in: .whitespaces)) {
                updated[index] = prefix + updated[index]
            }
        }
        note.body = updated.joined(separator: "\n")
    }

    private func formatPrefix(for line: String) -> String {
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        for prefix in ["## ", "- [ ] ", "> ", "Question: ", "Claim: ", "Evidence: ", "Source: ", "Task: "] where trimmed.hasPrefix(prefix) {
            return prefix
        }
        return ""
    }

    private func applyCopiedFormat() {
        guard !copiedFormat.isEmpty else { return }
        prefixSelectedLine(copiedFormat)
    }

    private func moveLine(at index: Int, offset: Int) {
        var updated = lines
        let destination = index + offset
        guard updated.indices.contains(index), updated.indices.contains(destination) else { return }
        updated.swapAt(index, destination)
        selectedLineIndex = destination
        selectedLineIndexes = [destination]
        note.body = updated.joined(separator: "\n")
    }

    private func moveLine(from source: Int, to destination: Int) {
        moveLines(from: [source], to: destination)
    }

    private func moveLines(from sources: [Int], to destination: Int) {
        var updated = lines
        let moving = sources.filter { updated.indices.contains($0) }.sorted()
        guard !moving.isEmpty, updated.indices.contains(destination) else { return }
        let items = moving.map { updated[$0] }
        for index in moving.reversed() {
            updated.remove(at: index)
        }
        let removedBeforeDestination = moving.filter { $0 < destination }.count
        let insertion = min(max(destination - removedBeforeDestination, 0), updated.count)
        updated.insert(contentsOf: items, at: insertion)
        let newSelection = Set(insertion..<(insertion + items.count))
        selectedLineIndex = insertion
        selectedLineIndexes = newSelection
        note.body = updated.joined(separator: "\n")
    }

    private func duplicateLine(at index: Int) {
        var updated = lines
        guard updated.indices.contains(index) else { return }
        updated.insert(updated[index], at: index + 1)
        selectedLineIndex = index + 1
        selectedLineIndexes = [index + 1]
        note.body = updated.joined(separator: "\n")
    }

    private func deleteLine(at index: Int) {
        var updated = lines
        guard updated.indices.contains(index) else { return }
        updated.remove(at: index)
        if updated.isEmpty { updated = [""] }
        selectedLineIndex = min(index, updated.count - 1)
        selectedLineIndexes = [selectedLineIndex]
        note.body = updated.joined(separator: "\n")
    }

    private func dragPayload(for index: Int) -> String {
        let payload = selectedLineIndexes.contains(index) ? selectedIndexes : [index]
        return payload.map(String.init).joined(separator: ",")
    }
}

private struct CraftBlockRow: View {
    var block: EditorBlock
    @Binding var text: String
    var isSelected: Bool
    var select: () -> Void
    var moveUp: () -> Void
    var moveDown: () -> Void
    var duplicate: () -> Void
    var delete: () -> Void
    var insertBelow: () -> Void
    var dragPayload: String
    var droppedOn: ([Int]) -> Void

    private var kind: KnowledgeBlockKind { block.kind }

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Button(action: select) {
                Image(systemName: isSelected ? "line.3.horizontal" : kind.systemImage)
                    .font(.caption.weight(.black))
                    .frame(width: isSelected ? 32 : 24, height: isSelected ? 32 : 24)
                    .foregroundStyle(isSelected ? Color.white : Color.accentColor.opacity(0.72))
                    .background(isSelected ? Color.accentColor : Color.accentColor.opacity(0.08), in: Circle())
            }
            .buttonStyle(.plain)
            .contextMenu { menuItems }

            TextField(placeholder, text: $text, axis: .vertical)
                .font(font)
                .fontWeight(weight)
                .lineLimit(1...8)
                .textFieldStyle(.plain)
                .textInputAutocapitalization(.sentences)
                .padding(.vertical, 5)

            if isSelected {
                HStack(spacing: 8) {
                    Button(action: insertBelow) {
                        Image(systemName: "plus.circle.fill")
                    }
                    Button(action: duplicate) {
                        Image(systemName: "plus.square.on.square")
                    }
                    Menu {
                        menuItems
                    } label: {
                        Image(systemName: "ellipsis.circle.fill")
                    }
                }
                .buttonStyle(.plain)
                .foregroundStyle(Color.accentColor)
                .padding(.top, 6)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(isSelected ? Color.accentColor.opacity(0.08) : Color.clear, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .contentShape(Rectangle())
        .onTapGesture(perform: select)
        .onLongPressGesture(minimumDuration: 0.25, perform: select)
        .draggable(dragPayload)
        .dropDestination(for: String.self) { items, _ in
            guard let first = items.first else { return false }
            let sources = first.split(separator: ",").compactMap { Int($0) }
            guard !sources.isEmpty else { return false }
            droppedOn(sources)
            return true
        }
        .contextMenu { menuItems }
    }

    @ViewBuilder
    private var menuItems: some View {
        Button("Move Up", systemImage: "arrow.up", action: moveUp)
        Button("Move Down", systemImage: "arrow.down", action: moveDown)
        Button("Duplicate", systemImage: "plus.square.on.square", action: duplicate)
        Button("Insert Below", systemImage: "plus.circle", action: insertBelow)
        Button("Delete", systemImage: "trash", role: .destructive, action: delete)
    }

    private var placeholder: String {
        switch kind {
        case .heading: return "Heading"
        case .checklist: return "- [ ] Task"
        case .quote: return "Quote"
        case .question: return "Question"
        case .claim: return "Claim"
        case .source: return "Source"
        case .evidence: return "Evidence"
        default: return "Block"
        }
    }

    private var font: Font {
        switch kind {
        case .heading: return .system(.title2, design: .rounded)
        case .quote: return .title3.italic()
        case .callout, .question, .claim: return .headline
        default: return .body
        }
    }

    private var weight: Font.Weight {
        switch kind {
        case .heading, .question, .claim: return .black
        case .checklist, .source, .evidence: return .semibold
        default: return .regular
        }
    }
}

private struct CompactEditorDock: View {
    @Binding var size: TextEditingWidgetSize
    var canPasteFormat: Bool
    var makeBold: () -> Void
    var makeItalic: () -> Void
    var makeStrike: () -> Void
    var copyFormat: () -> Void
    var pasteFormat: () -> Void
    var showStyle: () -> Void
    var showLink: () -> Void
    var makeTask: () -> Void
    var save: () -> Void
    var insert: (KnowledgeBlockKind) -> Void

    var body: some View {
        VStack(spacing: 10) {
            if size == .large {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 54), spacing: 8)], spacing: 8) {
                    ForEach(expandedKinds) { kind in
                        Button {
                            insert(kind)
                        } label: {
                            VStack(spacing: 4) {
                                Image(systemName: kind.systemImage)
                                Text(kind.displayName)
                                    .font(.caption2.weight(.bold))
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.72)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                        }
                        .buttonStyle(.plain)
                        .background(Color.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 13, style: .continuous))
                    }
                }
            }

            HStack(spacing: 8) {
                dockButton(size == .small ? "" : "Style", "paintbrush", action: showStyle)
                dockButton(size == .small ? "" : size.rawValue.capitalized, size.systemImage) {
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
                        size = size.next
                    }
                }
                dockButton(size == .small ? "" : "Link", "link.badge.plus", action: showLink)
                dockButton(size == .small ? "" : "Task", "checkmark.square", action: makeTask)
                if size != .small {
                    Menu {
                        Button("Bold", systemImage: "bold", action: makeBold)
                        Button("Italic", systemImage: "italic", action: makeItalic)
                        Button("Strike", systemImage: "strikethrough", action: makeStrike)
                        Button("Copy Format", systemImage: "doc.on.doc", action: copyFormat)
                        Button("Paste Format", systemImage: "doc.on.clipboard", action: pasteFormat)
                            .disabled(!canPasteFormat)
                    } label: {
                        Image(systemName: "textformat")
                            .font(.headline.weight(.black))
                            .frame(width: 38, height: 42)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Text formatting")
                }
                Button {
                    save()
                    UIApplication.dismissActiveKeyboard()
                } label: {
                    Image(systemName: "checkmark")
                        .font(.headline.weight(.black))
                        .foregroundStyle(.white)
                        .frame(width: 38, height: 42)
                        .background(Color.accentColor, in: Circle())
                }
                .accessibilityLabel("Save")
            }
            .frame(maxWidth: .infinity)
        }
        .commandFloatingPanel(padding: 10)
    }

    private var expandedKinds: [KnowledgeBlockKind] {
        [.heading, .checklist, .quote, .question, .claim, .evidence, .source, .flashcard, .linkedItem, .divider]
    }

    private func dockButton(_ title: String, _ image: String, action: @escaping () -> Void) -> some View {
        let accessibilityTitle = title.isEmpty ? image : title
        return Button(action: action) {
            VStack(spacing: 3) {
                Image(systemName: image)
                    .font(.headline.weight(.black))
                if !title.isEmpty {
                    Text(title)
                        .font(.caption2.weight(.bold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.72)
                }
            }
            .frame(width: 38, height: 42)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(accessibilityTitle)
    }
}

private struct CraftStylePanel: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var note: FieldNote
    @Binding var tagText: String

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 14)], spacing: 14) {
                    styleTile("Text Color", "paintbrush.pointed", .primary) { addTag("styled") }
                    styleTile("System Font", "textformat", .primary) { addTag("system-font") }
                    styleTile("Cover", "photo", .secondary) { addTag("cover") }
                    styleTile("Backdrop", "rectangle.fill", .secondary) { addTag("backdrop") }
                    styleTile("Paper", "doc.text", .secondary) { addTag("paper") }
                    styleTile("Separators", "line.3.horizontal", .secondary) { appendIfMissing("---") }
                    styleTile("Permanent", ZettelCardRole.permanent.systemImage, .green) { addTag("permanent") }
                    styleTile("Source", ZettelCardRole.source.systemImage, .blue) { addTag("source") }
                }
                .padding(18)
            }
            .commandFormBackground()
            .navigationTitle("Card Style")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }

    private func styleTile(_ title: String, _ image: String, _ color: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 14) {
                Image(systemName: image)
                    .font(.title.weight(.black))
                    .foregroundStyle(color)
                Spacer(minLength: 10)
                Text(title)
                    .font(.title3.weight(.black))
                    .foregroundStyle(.primary)
            }
            .frame(maxWidth: .infinity, minHeight: 128, alignment: .leading)
            .commandDocumentSurface()
        }
        .buttonStyle(.plain)
    }

    private func addTag(_ tag: String) {
        var tags = AppModel.parseTags(tagText)
        if !tags.contains(where: { $0.localizedCaseInsensitiveCompare(tag) == .orderedSame }) {
            tags.append(tag)
        }
        tagText = tags.joined(separator: ", ")
    }

    private func appendIfMissing(_ block: String) {
        if !note.body.topiaBlockLines.contains(block) {
            note.body = note.body.trimmingCharacters(in: .whitespacesAndNewlines) + "\n\(block)"
        }
    }
}

private struct NoteZettelPanel: View {
    @EnvironmentObject private var model: AppModel
    @Binding var note: FieldNote
    @State private var selectedEntity: EntityReference?

    private var entity: EntityReference {
        model.entity(for: note)
    }

    private var links: [(RecordLink, EntitySummary)] {
        model.linkedSummaries(for: entity)
    }

    private var wikilinks: [String] {
        note.body.topiaWikilinkTitles
    }

    private var linkedReferences: Set<EntityReference> {
        Set(links.map { link, _ in
            link.source == entity ? link.target : link.source
        })
    }

    private var unlinkedMentions: [EntitySummary] {
        let body = note.body.lowercased()
        let explicit = Set(wikilinks.map { $0.lowercased() })
        return model.allEntitySummaries(includeArchived: false)
            .filter { $0.reference != entity }
            .filter { !linkedReferences.contains($0.reference) }
            .filter { summary in
                let title = summary.title.trimmingCharacters(in: .whitespacesAndNewlines)
                guard title.count >= 3 else { return false }
                let lower = title.lowercased()
                return explicit.contains(lower) || body.containsWholePhrase(lower)
            }
            .prefix(8)
            .map { $0 }
    }

    private var qualityWarnings: [(String, String, String)] {
        var warnings: [(String, String, String)] = []
        if note.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            warnings.append(("Add a title", "textformat", "A named card is easier to wikilink and find from Graph."))
        }
        if note.body.wordCount > 180 {
            warnings.append(("Split or outline", "rectangle.split.2x1", "This card is getting document-sized. Consider turning sections into linked atomic cards."))
        }
        if wikilinks.isEmpty && links.isEmpty {
            warnings.append(("Connect it", "link.badge.plus", "Orphan cards are easy to lose. Add a wikilink or a formal Receptacle link."))
        }
        if note.zettelAnalysis.role == .source && !note.tags.contains(where: { $0.localizedCaseInsensitiveContains("source") }) {
            warnings.append(("Mark source", "quote.bubble", "Source cards should be tagged clearly so proof and ideas stay separated."))
        }
        if note.zettelAnalysis.questionCount > 0 && !note.zettelAnalysis.hasDivider {
            warnings.append(("Add recall divider", "rectangle.on.rectangle.angled", "Use a divider after a question when you want this to act like a recall card."))
        }
        return warnings
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("Card Network", systemImage: "rectangle.stack.badge.plus")
                    .font(.headline.weight(.bold))
                Spacer()
                ZettelRolePill(role: note.zettelAnalysis.role, compact: true)
            }

            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) { networkPills }
                VStack(alignment: .leading, spacing: 8) { networkPills }
            }

            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) { networkActions }
                VStack(alignment: .leading, spacing: 8) { networkActions }
            }

            if !wikilinks.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Wikilinks")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.secondary)
                    TagChipsView(tags: wikilinks.map { "[[\($0)]]" })
                }
            }

            if !note.zettelAnalysis.suggestedTags.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Suggested structure")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.secondary)
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 8) { suggestionButtons }
                        VStack(alignment: .leading, spacing: 8) { suggestionButtons }
                    }
                }
            }

            if !qualityWarnings.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Card quality")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.secondary)
                    ForEach(qualityWarnings, id: \.0) { title, icon, body in
                        Label {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(title)
                                    .font(.subheadline.weight(.semibold))
                                Text(body)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        } icon: {
                            Image(systemName: icon)
                                .foregroundStyle(Color.accentColor)
                        }
                        .padding(8)
                        .background(Color.accentColor.opacity(0.055), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                }
            }

            if !unlinkedMentions.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Mentions to link")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.secondary)
                    ForEach(unlinkedMentions) { summary in
                        Button {
                            CommandCenterHaptics.shared.selection()
                            _ = model.saveLink(source: entity, target: summary.reference, relationship: .related, note: "Mentioned in card")
                        } label: {
                            HStack(spacing: 10) {
                                EntityIconBadge(systemImage: summary.systemImageName, tint: summary.reference.kind.tintColor, size: 30)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(summary.title)
                                        .font(.subheadline.weight(.semibold))
                                    Text(summary.reference.kind.displayName)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                Image(systemName: "link.badge.plus")
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            if !links.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Backlinks")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.secondary)
                    ForEach(links.prefix(5), id: \.0.id) { link, summary in
                        Button {
                            CommandCenterHaptics.shared.selection()
                            selectedEntity = summary.reference
                        } label: {
                            HStack(spacing: 10) {
                                EntityIconBadge(
                                    systemImage: link.source == entity ? CommandCenterIcon.outgoingLink.rawValue : CommandCenterIcon.incomingLink.rawValue,
                                    tint: summary.reference.kind.tintColor,
                                    size: 30
                                )
                                Text(summary.title)
                                    .font(.subheadline.weight(.semibold))
                                    .lineLimit(1)
                                Spacer()
                                Text(link.relationship.rawValue)
                                    .font(.caption.weight(.medium))
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .sheet(item: $selectedEntity) { entity in
            BinderEntityEditor(entity: entity)
        }
    }

    @ViewBuilder
    private var networkPills: some View {
        MetadataPill(text: "\(links.filter { $0.0.source == entity }.count) out", systemImage: CommandCenterIcon.outgoingLink.rawValue, color: .accentColor)
        MetadataPill(text: "\(links.filter { $0.0.target == entity }.count) in", systemImage: CommandCenterIcon.incomingLink.rawValue, color: .accentColor)
        MetadataPill(text: "\(note.zettelAnalysis.blockCount) blocks", systemImage: "square.stack.3d.up")
        MetadataPill(text: "\(note.zettelAnalysis.taskCount) tasks", systemImage: "checkmark.square", color: note.zettelAnalysis.taskCount > 0 ? .orange : .secondary)
        MetadataPill(text: note.zettelAnalysis.isRecallReady ? "Recall-ready" : "Notecard", systemImage: "rectangle.on.rectangle.angled", color: note.zettelAnalysis.isRecallReady ? .green : .secondary)
    }

    @ViewBuilder
    private var networkActions: some View {
        Button {
            linkWikilinks()
        } label: {
            Label("Link Wikilinks", systemImage: "link.badge.plus")
        }
        .buttonStyle(.bordered)
        .controlSize(.small)
        .disabled(wikilinks.isEmpty)

        Button {
            markPermanent()
        } label: {
            Label("Permanent", systemImage: "checkmark.seal")
        }
        .buttonStyle(.bordered)
        .controlSize(.small)

        Button {
            appendIndexBacklink()
        } label: {
            Label("Index Entry", systemImage: "list.bullet.rectangle")
        }
        .buttonStyle(.bordered)
        .controlSize(.small)

        Button {
            UIPasteboard.general.string = "[[\(note.displayTitle)]]"
        } label: {
            Label("Copy Link", systemImage: "brackets.square")
        }
        .buttonStyle(.bordered)
        .controlSize(.small)
    }

    @ViewBuilder
    private var suggestionButtons: some View {
        ForEach(note.zettelAnalysis.suggestedTags, id: \.self) { tag in
            Button {
                addTag(tag)
            } label: {
                Label(tag, systemImage: "number")
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
            .disabled(note.tags.contains(where: { $0.localizedCaseInsensitiveCompare(tag) == .orderedSame }))
        }
    }

    private func linkWikilinks() {
        let titles = Set(wikilinks.map { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() })
        guard !titles.isEmpty else { return }

        let summaries = model.allEntitySummaries(includeArchived: false)
            .filter { $0.reference != entity }
            .filter { titles.contains($0.title.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()) }

        for summary in summaries {
            _ = model.saveLink(source: entity, target: summary.reference, relationship: .related, note: "Linked from wikilink")
        }
    }

    private func markPermanent() {
        addTag("permanent")
    }

    private func addTag(_ tag: String) {
        guard !note.tags.contains(where: { $0.localizedCaseInsensitiveCompare(tag) == .orderedSame }) else { return }
        note.tags.append(tag)
    }

    private func appendIndexBacklink() {
        let line = "Index entry: [[\(note.displayTitle)]]"
        guard !note.body.contains(line) else { return }
        note.body = note.body.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? line : "\(note.body)\n\(line)"
    }

    private var cardRole: String {
        let tags = Set(note.tags.map { $0.lowercased() })
        if tags.contains("permanent") || note.body.contains("[[") { return "Permanent card" }
        if tags.contains("source") || tags.contains("web") { return "Source card" }
        if note.isUrgent || note.followUpRequired { return "Action card" }
        return "Fleeting card"
    }
}

private extension String {
    func containsWholePhrase(_ phrase: String) -> Bool {
        guard !phrase.isEmpty else { return false }
        let escaped = NSRegularExpression.escapedPattern(for: phrase)
        let pattern = #"(?<![A-Za-z0-9])"# + escaped + #"(?![A-Za-z0-9])"#
        return range(of: pattern, options: [.regularExpression, .caseInsensitive]) != nil
    }
}

private struct GeneratedText: Identifiable {
    var id = UUID()
    var title: String
    var body: String
    var tags: [String]
}
