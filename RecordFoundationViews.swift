import SwiftUI
import UIKit

struct StyledRecordTitle: View {
    var text: String
    var style: ItemDisplayStyle
    var font: Font = .headline
    var isStruck = false

    var body: some View {
        Text(text)
            .font(font)
            .fontWeight(style.titleStyle == .bold || style.titleStyle == .boldItalic ? .semibold : .regular)
            .italic(style.titleStyle == .italic || style.titleStyle == .boldItalic)
            .strikethrough(isStruck, color: .secondary)
            .foregroundStyle(style.accentColor.swiftUIColor ?? .primary)
    }
}

struct LinkedItemsSection: View {
    var entity: EntityReference

    var body: some View {
        Section {
            LinkedItemsPanel(entity: entity)
        } header: {
            Text("Linked Items")
        }
    }
}

/// Reusable linked-item surface for both Form sections and custom document-style layouts.
struct LinkedItemsPanel: View {
    @EnvironmentObject private var model: AppModel
    var entity: EntityReference
    @State private var showAddLink = false
    @State private var editingLink: RecordLink?
    @State private var selectedEntity: EntityReference?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            let links = model.linkedSummaries(for: entity)
            if links.isEmpty {
                Text("No linked items yet.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(links, id: \.0.id) { link, summary in
                    Button {
                        selectedEntity = summary.reference
                    } label: {
                        LinkedItemRow(link: link, summary: summary, current: entity)
                    }
                    .buttonStyle(.plain)
                        .contextMenu {
                            Button("Open Item", systemImage: "arrow.up.right.square") {
                                selectedEntity = summary.reference
                            }
                            Button("Edit Link", systemImage: "slider.horizontal.3") {
                                editingLink = link
                            }
                            Button("Copy Summary") {
                                UIPasteboard.general.string = "\(summary.title)\n\(summary.detail)"
                            }
                            Button("Remove Link", role: .destructive) {
                                model.deleteLink(link)
                            }
                        }
                }
            }

            Button {
                showAddLink = true
            } label: {
                Label("Add Link", systemImage: "link.badge.plus")
            }
            .simultaneousGesture(TapGesture().onEnded {
                CommandCenterHaptics.shared.tap()
            })
        }
        .sheet(isPresented: $showAddLink) {
            AddLinkSheet(source: entity)
        }
        .sheet(item: $editingLink) { link in
            EditLinkSheet(link: link)
        }
        .sheet(item: $selectedEntity) { entity in
            BinderEntityEditor(entity: entity)
        }
    }
}

struct EntityModePreview: View {
    @EnvironmentObject private var model: AppModel
    var entity: EntityReference
    var mode: ItemViewMode
    var fallbackTitle: String
    var fallbackSubtitle: String = ""
    var fallbackDetail: String = ""
    var editableText: Binding<String>?
    var showLinkedItems = true
    var showsSharedPreviewLabel = true

    private var summary: EntitySummary? {
        model.entitySummary(for: entity)
    }

    private var title: String {
        summary?.title.nilIfBlank ?? fallbackTitle.nilIfBlank ?? entity.kind.displayName
    }

    private var subtitle: String {
        summary?.subtitle.nilIfBlank ?? fallbackSubtitle
    }

    private var detail: String {
        summary?.detail.nilIfBlank ?? fallbackDetail
    }

    private var linkCount: Int {
        model.links(for: entity).count
    }

    private var modeTint: Color {
        switch mode {
        case .plain: return .secondary
        case .fancy: return Color.accentColor
        case .merged: return .blue
        case .experimental: return .purple
        }
    }

    var body: some View {
        if mode != .plain {
            VStack(alignment: .leading, spacing: 12) {
                if mode == .fancy {
                    fancyHeader
                }

                HStack(alignment: .top, spacing: 12) {
                    EntityIconBadge(systemImage: summary?.systemImageName ?? entity.kind.defaultSystemImageName, tint: modeTint)

                    VStack(alignment: .leading, spacing: 4) {
                        Text(mode.displayName)
                            .font(.caption.weight(.black))
                            .foregroundStyle(.secondary)
                        Text(title)
                            .font(mode == .fancy ? .title3.weight(.black) : .headline.weight(.bold))
                            .lineLimit(2)
                        if !subtitle.isEmpty {
                            Text(subtitle)
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)
                                .lineLimit(2)
                        }
                    }
                    Spacer(minLength: 0)
                }

                if !detail.isEmpty {
                    Text(detail)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(mode == .experimental ? 8 : mode == .fancy ? 5 : 3)
                        .fixedSize(horizontal: false, vertical: true)
                }

                if mode == .experimental, let editableText {
                    ExperimentalTextWidget(text: editableText)
                } else if mode == .merged {
                    modeMetadata
                }

                if showLinkedItems, mode == .experimental || mode == .merged {
                    LinkedItemsPanel(entity: entity)
                        .padding(.top, 2)
                }

                modeActionRow
            }
            .padding(14)
            .commandCardSurface()
            .animation(.spring(response: 0.28, dampingFraction: 0.88), value: mode)
        }
    }

    private var fancyHeader: some View {
        HStack(spacing: 8) {
            if showsSharedPreviewLabel {
                MetadataPill(text: entity.kind.displayName, systemImage: entity.kind.defaultSystemImageName, color: modeTint)
            }
            MetadataPill(text: "\(linkCount) links", systemImage: "link", color: modeTint)
            Spacer(minLength: 0)
        }
    }

    @ViewBuilder
    private var modeMetadata: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 8) {
                MetadataPill(text: entity.kind.displayName, systemImage: entity.kind.defaultSystemImageName)
                MetadataPill(text: "\(linkCount) links", systemImage: "link")
                MetadataPill(text: mode.displayName, systemImage: "rectangle.stack")
            }
            VStack(alignment: .leading, spacing: 8) {
                MetadataPill(text: entity.kind.displayName, systemImage: entity.kind.defaultSystemImageName)
                MetadataPill(text: "\(linkCount) links", systemImage: "link")
                MetadataPill(text: mode.displayName, systemImage: "rectangle.stack")
            }
        }
    }

    private var modeActionRow: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 8) {
                compactActions
            }
            VStack(alignment: .leading, spacing: 8) {
                compactActions
            }
        }
        .font(.caption.weight(.bold))
        .buttonStyle(.bordered)
        .controlSize(.small)
    }

    @ViewBuilder
    private var compactActions: some View {
        Button {
            UIPasteboard.general.string = title
        } label: {
            Label("Copy", systemImage: "doc.on.doc")
                .lineLimit(1)
                .minimumScaleFactor(0.78)
        }
        Button {
            UIPasteboard.general.string = "[[\(title)]]"
        } label: {
            Label("Wikilink", systemImage: "link")
                .lineLimit(1)
                .minimumScaleFactor(0.78)
        }
        MetadataPill(text: "\(linkCount)", systemImage: "point.3.connected.trianglepath.dotted", color: modeTint)
    }
}

/// Shared Merged/Experimental editor shell.
///
/// The point is that each entity keeps its own meaningful controls, but the page
/// rhythm stays the same: title, dynamic metadata, block text, tags, backlinks,
/// and a bottom block-action tray.
struct UniversalMergedItemEditor<DynamicFields: View>: View {
    var entity: EntityReference
    var mode: ItemViewMode
    var modeTitle: String
    var iconName: String
    var showLinkedItems: Bool
    var showPreviewCard: Bool
    var showSharedPreviewLabel: Bool
    var compactPadding: Bool
    @Binding var title: String
    @Binding var subtitle: String
    @Binding var bodyText: String
    @Binding var tagsText: String
    var save: () -> Void
    private let dynamicFields: DynamicFields

    init(
        entity: EntityReference,
        mode: ItemViewMode,
        modeTitle: String,
        iconName: String,
        title: Binding<String>,
        subtitle: Binding<String>,
        bodyText: Binding<String>,
        tagsText: Binding<String>,
        showLinkedItems: Bool = true,
        showPreviewCard: Bool = false,
        showSharedPreviewLabel: Bool = true,
        compactPadding: Bool = true,
        save: @escaping () -> Void,
        @ViewBuilder dynamicFields: () -> DynamicFields
    ) {
        self.entity = entity
        self.mode = mode
        self.modeTitle = modeTitle
        self.iconName = iconName
        self.showLinkedItems = showLinkedItems
        self.showPreviewCard = showPreviewCard
        self.showSharedPreviewLabel = showSharedPreviewLabel
        self.compactPadding = compactPadding
        _title = title
        _subtitle = subtitle
        _bodyText = bodyText
        _tagsText = tagsText
        self.save = save
        self.dynamicFields = dynamicFields()
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            ScrollView {
                VStack(alignment: .leading, spacing: compactPadding ? 12 : CommandCenterMetrics.sectionSpacing) {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(alignment: .center, spacing: 10) {
                            Image(systemName: iconName)
                                .font(.headline.weight(.black))
                                .foregroundStyle(mode == .experimental ? Color.purple : Color.accentColor)
                                .frame(width: 34, height: 34)
                                .background((mode == .experimental ? Color.purple : Color.accentColor).opacity(0.12), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                            Text(modeTitle)
                                .font(.caption.weight(.black))
                                .foregroundStyle(mode == .experimental ? Color.purple : Color.accentColor)
                            Spacer(minLength: 0)
                        }
                        TextField("\(entity.kind.displayName) title", text: $title)
                            .font(.system(.largeTitle, design: .rounded).weight(.black))
                            .textFieldStyle(.plain)
                        TextField("Subtitle, status, or classification", text: $subtitle)
                            .font(.headline.weight(.semibold))
                            .textFieldStyle(.plain)
                            .foregroundStyle(.secondary)
                        dynamicFields
                    }
                    .commandDocumentSurface(padding: compactPadding ? 12 : 18)

                    VStack(alignment: .leading, spacing: 10) {
                        Label("Blocks", systemImage: "square.stack.3d.up")
                            .font(.headline.weight(.black))
                        TextEditor(text: $bodyText)
                            .frame(minHeight: mode == .experimental ? 320 : 250)
                            .scrollContentBackground(.hidden)
                        WordCountLine(text: bodyText)
                            .allowsHitTesting(false)
                        BlockEditorBasics(text: $bodyText)
                    }
                    .commandDocumentSurface(padding: compactPadding ? 12 : 16)

                    VStack(alignment: .leading, spacing: 8) {
                        Label("Tags and task state", systemImage: "number")
                            .font(.headline.weight(.black))
                        TextField("task, not-yet-completed, support", text: $tagsText)
                            .textInputAutocapitalization(.never)
                            .textFieldStyle(.plain)
                        TagChipsView(tags: AppModel.parseTags(tagsText))
                    }
                    .commandDocumentSurface(padding: compactPadding ? 12 : 16)

                    if showPreviewCard {
                        EntityModePreview(
                            entity: entity,
                            mode: mode,
                            fallbackTitle: title,
                            fallbackSubtitle: subtitle,
                            fallbackDetail: bodyText,
                            editableText: $bodyText,
                            showLinkedItems: false,
                            showsSharedPreviewLabel: showSharedPreviewLabel
                        )
                    }

                    if showLinkedItems {
                        LinkedItemsPanel(entity: entity)
                            .commandDocumentSurface(padding: compactPadding ? 12 : 16)
                    }

                    Button {
                        save()
                    } label: {
                        Label("Save \(entity.kind.displayName)", systemImage: "checkmark.circle.fill")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                }
                .padding(compactPadding ? 12 : 18)
                .padding(.bottom, 120)
            }

            ExperimentalTextWidget(text: $bodyText, save: save)
                .padding(.horizontal, 18)
                .padding(.bottom, 12)
        }
        .commandFormBackground()
        .commandDismissKeyboardToolbar()
        .navigationTitle(modeTitle)
    }
}

private struct LinkedItemRow: View {
    var link: RecordLink
    var summary: EntitySummary
    var current: EntityReference

    private var isOutgoing: Bool {
        link.source == current
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top, spacing: 10) {
                EntityIconBadge(
                    systemImage: summary.systemImageName,
                    tint: summary.reference.kind.tintColor,
                    size: 34
                )

                VStack(alignment: .leading, spacing: 4) {
                    Text(summary.title)
                        .font(.subheadline.weight(.semibold))
                        .lineLimit(2)
                    if !summary.subtitle.isEmpty {
                        Text(summary.subtitle)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
                Spacer()
                Text(link.relationship.rawValue)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
            }

            Label(directionText, systemImage: isOutgoing ? CommandCenterIcon.outgoingLink.rawValue : CommandCenterIcon.incomingLink.rawValue)
                .font(.caption2.weight(.bold))
                .foregroundStyle(Color.accentColor)
                .lineLimit(1)

            if !link.note.isEmpty {
                Text(link.note)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
        }
        .commandDenseRowSurface(padding: 12)
    }

    private var directionText: String {
        isOutgoing ? "Current item -> linked item" : "Linked item -> current item"
    }
}

struct AddLinkSheet: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var model: AppModel
    var source: EntityReference
    var title: String = "Add Link"
    @State private var selectedKind: EntityKind = .note
    @State private var query = ""
    @State private var relationship: LinkRelationship = .related
    @State private var note = ""
    @State private var includeArchived = false
    @State private var savedLinkID: UUID?

    private var sourceSummary: EntitySummary? {
        model.entitySummary(for: source)
    }

    var body: some View {
        NavigationStack {
            List {
                if sourceSummary == nil {
                    Section {
                        ContentUnavailableView(
                            "Save this item first",
                            systemImage: "square.and.arrow.down",
                            description: Text("Links need a saved source record so the graph does not create an orphan relationship.")
                        )
                    }
                } else {
                Section {
                    if let sourceSummary {
                        EntitySummaryRow(summary: sourceSummary)
                    }
                    Picker("Type", selection: $selectedKind) {
                        ForEach(EntityKind.allCases) { kind in
                            Text(kind.pluralName).tag(kind)
                        }
                    }
                    TextField("Search", text: $query)
                        .textInputAutocapitalization(.never)
                    Picker("Relationship", selection: $relationship) {
                        ForEach(LinkRelationship.allCases) { relationship in
                            Text(relationship.rawValue).tag(relationship)
                        }
                    }
                    TextField("Link note", text: $note, axis: .vertical)
                        .lineLimit(2...5)
                    Toggle("Include archived", isOn: $includeArchived)
                }

                Section("Matches") {
                    let matches = model.entitySummaries(
                        kind: selectedKind,
                        query: query,
                        excluding: source,
                        includeArchived: includeArchived
                    )
                    if matches.isEmpty {
                        ContentUnavailableView("No matches", systemImage: "link", description: Text("Try another type or search term."))
                    } else {
                        ForEach(matches) { summary in
                            let duplicate = isDuplicate(summary.reference)
                            Button {
                                if model.saveLink(source: source, target: summary.reference, relationship: relationship, note: note) {
                                    savedLinkID = summary.reference.itemID
                                }
                            } label: {
                                EntitySummaryRow(summary: summary, duplicateRelationship: duplicate)
                            }
                            .buttonStyle(.plain)
                            .disabled(duplicate)
                        }
                    }
                }
                }
            }
            .commandGroupedList()
            .navigationTitle(title)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(savedLinkID == nil ? "Cancel" : "Done") { dismiss() }
                }
            }
            .alert("Link saved", isPresented: Binding(
                get: { savedLinkID != nil },
                set: { if !$0 { savedLinkID = nil } }
            )) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("The relationship was saved without closing the card editor.")
            }
            .onAppear {
                selectedKind = EntityKind.allCases.first(where: { $0 != source.kind }) ?? .note
            }
        }
    }

    private func isDuplicate(_ target: EntityReference) -> Bool {
        model.links(for: source).contains { link in
            link.relationship == relationship &&
                ((link.source == source && link.target == target) ||
                 (link.source == target && link.target == source))
        }
    }
}

struct EditLinkSheet: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var model: AppModel
    @State private var draft: RecordLink
    @State private var showDeleteConfirmation = false
    @State private var replacementKind: EntityKind
    @State private var replacementQuery = ""
    @State private var includeArchived = false

    init(link: RecordLink) {
        _draft = State(initialValue: link)
        _replacementKind = State(initialValue: link.target.kind)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Endpoints") {
                    if let source = model.entitySummary(for: draft.source) {
                        EntitySummaryRow(summary: source)
                    }
                    if let target = model.entitySummary(for: draft.target) {
                        EntitySummaryRow(summary: target)
                    }

                    Button("Swap Direction", systemImage: "arrow.left.arrow.right") {
                        let oldSource = draft.source
                        draft.source = draft.target
                        draft.target = oldSource
                        replacementKind = draft.target.kind
                    }
                }

                Section("Relationship") {
                    Picker("Label", selection: $draft.relationship) {
                        ForEach(LinkRelationship.allCases) { relationship in
                            Text(relationship.rawValue).tag(relationship)
                        }
                    }

                    TextField("Link note", text: $draft.note, axis: .vertical)
                        .lineLimit(2...7)
                }

                DisclosureGroup("Change Target") {
                    Picker("Type", selection: $replacementKind) {
                        ForEach(EntityKind.allCases) { kind in
                            Text(kind.pluralName).tag(kind)
                        }
                    }
                    TextField("Search target", text: $replacementQuery)
                        .textInputAutocapitalization(.never)
                    Toggle("Include archived", isOn: $includeArchived)

                    let matches = model.entitySummaries(
                        kind: replacementKind,
                        query: replacementQuery,
                        excluding: draft.source,
                        includeArchived: includeArchived
                    )
                    ForEach(matches.prefix(8)) { summary in
                        Button {
                            draft.target = summary.reference
                        } label: {
                            EntitySummaryRow(
                                summary: summary,
                                duplicateRelationship: summary.reference == draft.target
                            )
                        }
                        .buttonStyle(.plain)
                        .disabled(summary.reference == draft.target)
                    }
                }

                Section {
                    Button("Delete Link", systemImage: "link.badge.minus", role: .destructive) {
                        showDeleteConfirmation = true
                    }
                }
            }
            .commandFormBackground()
            .navigationTitle("Edit Link")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        UIApplication.dismissActiveKeyboard()
                        if model.updateLink(draft) {
                            dismiss()
                        }
                    }
                }
            }
            .confirmationDialog("Delete this link?", isPresented: $showDeleteConfirmation, titleVisibility: .visible) {
                Button("Delete Link", role: .destructive) {
                    model.deleteLink(draft)
                    dismiss()
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This removes only the relationship. Both records stay intact.")
            }
        }
    }
}

struct EntitySummaryRow: View {
    var summary: EntitySummary
    var duplicateRelationship = false

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            EntityIconBadge(systemImage: summary.systemImageName, tint: summary.reference.kind.tintColor)
            VStack(alignment: .leading, spacing: 5) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(summary.title)
                        .font(.headline.weight(.semibold))
                        .lineLimit(2)
                    Spacer(minLength: 0)
                    if summary.isArchived {
                        Text("Archived")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.secondary)
                    }
                    if duplicateRelationship {
                        Text("Linked")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.secondary)
                    }
                }
                if !summary.subtitle.isEmpty {
                    Text(summary.subtitle)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                if !summary.detail.isEmpty {
                    Text(summary.detail)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
            }
        }
        .padding(.vertical, 4)
    }
}

struct ItemPresentationControls: View {
    @EnvironmentObject private var model: AppModel
    var entity: EntityReference
    @State private var showIconPicker = false

    private var style: ItemDisplayStyle {
        model.displayStyle(for: entity)
    }

    var body: some View {
        Section("Presentation") {
            Button {
                showIconPicker = true
            } label: {
                Label("Icon: \(currentIconName)", systemImage: model.systemImageName(for: entity))
            }
            .sheet(isPresented: $showIconPicker) {
                EntityIconPickerSheet(entity: entity)
                    .environmentObject(model)
            }

            if entity.kind != .note {
                Toggle("Pin to Binder Home", isOn: Binding(
                    get: { style.isPinnedToBinderHome },
                    set: { model.updateDisplayStyle(entity: entity, isPinnedToBinderHome: $0) }
                ))
            }

            Text("Fancy view now follows the active Receptacle theme. Per-item colors and image backdrops are kept out of the editor so cards feel like one coherent app.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var currentIconName: String {
        ReceptacleIconLibrary.displayName(for: model.systemImageName(for: entity))
    }
}

struct RecordActionsModifier: ViewModifier {
    @EnvironmentObject private var model: AppModel
    var entity: EntityReference
    var title: String
    @State private var showAddLink = false
    @State private var showDeleteConfirmation = false
    @State private var showIconPicker = false

    func body(content: Content) -> some View {
        content
            .contextMenu {
                commonActions
                Divider()
                typeSpecificActions
                Divider()
                displayMenu
                Divider()
                if isArchived {
                    Button("Restore", systemImage: "arrow.uturn.backward") {
                        run(.restore)
                    }
                } else {
                    Button("Archive", systemImage: "archivebox") {
                        run(.archive)
                    }
                }
                Button("Delete", systemImage: "trash", role: .destructive) {
                    showDeleteConfirmation = true
                }
            }
            .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                Button(role: .destructive) {
                    showDeleteConfirmation = true
                } label: {
                    Label("Delete", systemImage: "trash")
                }

                if isArchived {
                    Button {
                        run(.restore)
                    } label: {
                        Label("Restore", systemImage: "arrow.uturn.backward")
                    }
                    .tint(.blue)
                } else {
                    Button {
                        run(.archive)
                    } label: {
                        Label("Archive", systemImage: "archivebox")
                    }
                    .tint(.orange)
                }
            }
            .sheet(isPresented: $showAddLink) {
                AddLinkSheet(source: entity)
            }
            .sheet(isPresented: $showIconPicker) {
                EntityIconPickerSheet(entity: entity)
                    .environmentObject(model)
            }
            .confirmationDialog(
                "Delete \(title)?",
                isPresented: $showDeleteConfirmation,
                titleVisibility: .visible
            ) {
                Button("Delete Permanently", role: .destructive) {
                    run(.delete)
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This removes the item, its links, search entry, and owned attachments from this device. Archive is safer if you may need proof later.")
            }
    }

    @ViewBuilder
    private var commonActions: some View {
        Button("Link", systemImage: "link.badge.plus") {
            showAddLink = true
        }
        Button("Duplicate", systemImage: "plus.square.on.square") {
            run(.duplicate)
        }
        Button("Copy Summary", systemImage: "doc.on.doc") {
            run(.copySummary)
        }
        Button("Copy Wikilink", systemImage: "brackets.square") {
            run(.copyWikilink)
        }
        Menu("Task") {
            Button("Configure as Task", systemImage: EntityActionKind.createTask.systemImage) {
                run(.createTask)
            }
            Button("Not Yet Completed", systemImage: EntityActionKind.markTaskOpen.systemImage) {
                run(.markTaskOpen)
            }
            Button("Completed", systemImage: EntityActionKind.markTaskDone.systemImage) {
                run(.markTaskDone)
            }
            Button("Canceled", systemImage: EntityActionKind.markTaskCanceled.systemImage) {
                run(.markTaskCanceled)
            }
            Button("Add Support Marker", systemImage: EntityActionKind.markTaskSupport.systemImage) {
                run(.markTaskSupport)
            }
        }
        Button("Remind Tomorrow", systemImage: "bell.badge") {
            run(.remindTomorrow)
        }
    }

    @ViewBuilder
    private var typeSpecificActions: some View {
        switch entity.kind {
        case .note:
            if let note = model.notes.first(where: { $0.id == entity.itemID }) {
                Button(note.isPinned ? "Unpin" : "Pin", systemImage: note.isPinned ? "pin.slash" : "pin") {
                    var updated = note
                    updated.isPinned.toggle()
                    model.updateNote(updated)
                }
                Button(note.isUrgent ? "Clear Urgent" : "Make Urgent", systemImage: "exclamationmark.triangle") {
                    var updated = note
                    updated.isUrgent.toggle()
                    model.updateNote(updated)
                }
                Button(note.followUpRequired ? "Clear Follow-up" : "Needs Follow-up", systemImage: "arrow.uturn.forward") {
                    var updated = note
                    updated.followUpRequired.toggle()
                    model.updateNote(updated)
                }
                Menu("Turn Into") {
                    ForEach(BinderKind.allCases) { kind in
                        Button(kind.displayName) {
                            model.promote(note: note, to: kind)
                        }
                    }
                }
                Button("Checklist", systemImage: "checklist") {
                    model.convertToChecklist(note: note)
                }
                Button("Mark Permanent", systemImage: ZettelCardRole.permanent.systemImage) {
                    run(.markPermanent)
                }
                Button("Mark Source", systemImage: ZettelCardRole.source.systemImage) {
                    run(.markSource)
                }
                Button("Add Recall Divider", systemImage: "rectangle.on.rectangle.angled") {
                    var updated = note
                    if !updated.body.topiaBlockLines.contains("---") {
                        updated.body = updated.body.trimmingCharacters(in: .whitespacesAndNewlines) + "\n---\nAnswer:"
                    }
                    model.updateNote(updated)
                }
            }
        case .document:
            if let document = model.documents.first(where: { $0.id == entity.itemID }) {
                Button("Mark Submitted", systemImage: "paperplane") {
                    var updated = document
                    updated.submittedWhen = Date()
                    model.saveDocument(updated)
                }
                if let attachment = model.attachment(id: document.attachmentID) {
                    ShareLink(item: model.fileURL(for: attachment)) {
                        Label("Share Attachment", systemImage: "square.and.arrow.up")
                    }
                }
            }
        case .contact:
            if let contact = model.contacts.first(where: { $0.id == entity.itemID }) {
                if let phoneURL = url("tel", contact.phone) {
                    Link(destination: phoneURL) {
                        Label("Call", systemImage: "phone")
                    }
                }
                if let emailURL = url("mailto", contact.email) {
                    Link(destination: emailURL) {
                        Label("Email", systemImage: "envelope")
                    }
                }
                if !contact.phone.isEmpty {
                    Button("Copy Phone", systemImage: "doc.on.doc") {
                        UIPasteboard.general.string = contact.phone
                    }
                }
            }
        case .benefitApplication:
            if let application = model.applications.first(where: { $0.id == entity.itemID }) {
                Menu("Status") {
                    ForEach(BenefitStatus.allCases) { status in
                        Button(status.rawValue.capitalized) {
                            var updated = application
                            updated.status = status
                            model.saveApplication(updated)
                        }
                    }
                }
            }
        case .appointment:
            if let appointment = model.appointments.first(where: { $0.id == entity.itemID }) {
                Button("Mark Completed", systemImage: "checkmark.circle") {
                    var updated = appointment
                    if updated.result.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        updated.result = "Completed \(Date().compactStamp)"
                    }
                    model.saveAppointment(updated)
                }
                Button("Create Follow-up Note", systemImage: "note.text.badge.plus") {
                    if let note = model.createNote(
                        title: "Follow-up: \(appointment.title.isEmpty ? "Appointment" : appointment.title)",
                        body: appointment.followUp.isEmpty ? appointment.purpose : appointment.followUp,
                        tagText: "follow-up, appointment",
                        isPinned: false,
                        isUrgent: false,
                        followUpRequired: true
                    ) {
                        model.saveLink(
                            source: EntityReference(kind: .appointment, itemID: appointment.id),
                            target: EntityReference(kind: .note, itemID: note.id),
                            relationship: .followUp,
                            note: "Follow-up note created from appointment."
                        )
                    }
                }
            }
        case .dailyLog:
            EmptyView()
        case .moodEntry:
            if let entry = model.moodEntries.first(where: { $0.id == entity.itemID }) {
                Button("Create Follow-up Note", systemImage: "note.text.badge.plus") {
                    if let note = model.createNote(
                        title: "Follow-up: \(entry.displayTitle)",
                        body: entry.note.isEmpty ? "Mood entry follow-up from \(entry.entryDate.compactStamp)." : entry.note,
                        tagText: "mood, follow-up",
                        isPinned: false,
                        isUrgent: entry.stress >= 8 || entry.situationDifficulty >= 8,
                        followUpRequired: true
                    ) {
                        model.saveLink(
                            source: EntityReference(kind: .moodEntry, itemID: entry.id),
                            target: EntityReference(kind: .note, itemID: note.id),
                            relationship: .followUp,
                            note: "Created from mood entry."
                        )
                    }
                }
            }
        case .task, .noun, .nounType, .report, .webLink:
            EmptyView()
        }
    }

    private var displayMenu: some View {
        Menu("Display") {
            if entity.kind != .note {
                Button(displayStyle.isPinnedToBinderHome ? "Unpin from Binder Home" : "Pin to Binder Home", systemImage: displayStyle.isPinnedToBinderHome ? "pin.slash" : "pin") {
                    run(.pin)
                }
            }
            if entity.kind == .appointment {
                Button(displayStyle.isPinnedInSection ? "Unpin in Appointments" : "Pin in Appointments", systemImage: displayStyle.isPinnedInSection ? "pin.slash.fill" : "pin.fill") {
                    model.toggleSectionPin(entity)
                }
            }
            Button("Change Icon…", systemImage: "square.grid.2x2") {
                showIconPicker = true
            }
            Menu("Title") {
                ForEach(TitleTextStyle.allCases) { style in
                    Button(style.displayName) {
                        model.updateDisplayStyle(entity: entity, titleStyle: style)
                    }
                }
            }
            Menu("Density") {
                ForEach(RowDensity.allCases) { density in
                    Button(density.displayName) {
                        model.updateDisplayStyle(entity: entity, rowDensity: density)
                    }
                }
            }
        }
    }

    private var displayStyle: ItemDisplayStyle {
        model.displayStyle(for: entity)
    }

    private var isArchived: Bool {
        model.entitySummary(for: entity)?.isArchived == true
    }

    private func run(_ action: EntityActionKind) {
        let result = model.perform(action, on: entity)
        if let pasteboardText = result.pasteboardText {
            UIPasteboard.general.string = pasteboardText
        }
    }

    private func url(_ scheme: String, _ value: String) -> URL? {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        if scheme == "tel" {
            let allowed = CharacterSet(charactersIn: "+0123456789")
            let phone = String(trimmed.unicodeScalars.filter { allowed.contains($0) })
            guard !phone.isEmpty else { return nil }
            return URL(string: "tel:\(phone)")
        }
        if scheme == "mailto" {
            guard let encoded = trimmed.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) else { return nil }
            return URL(string: "mailto:\(encoded)")
        }
        return URL(string: "\(scheme):\(trimmed)")
    }
}

private struct EntityIconPickerSheet: View {
    @EnvironmentObject private var model: AppModel
    let entity: EntityReference
    @State private var selection: String = ""

    var body: some View {
        ReceptacleIconPickerSheet(
            title: "Choose Icon",
            selection: $selection,
            fallback: entity.kind.defaultSystemImageName
        )
        .onAppear {
            selection = model.displayStyle(for: entity).systemImageName
        }
        .onChange(of: selection) { _, newValue in
            model.updateDisplayStyle(entity: entity, systemImageName: newValue)
        }
    }
}

extension View {
    func recordActions(entity: EntityReference, title: String) -> some View {
        modifier(RecordActionsModifier(entity: entity, title: title))
    }
}

extension ItemAccentColor {
    var swiftUIColor: Color? {
        switch self {
        case .none: return nil
        case .blue: return .blue
        case .green: return .green
        case .orange: return .orange
        case .red: return .red
        case .purple: return .purple
        }
    }
}
