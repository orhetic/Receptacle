import SwiftUI

struct SearchView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""
    @State private var filters = SearchFilters.empty
    @State private var useStartDate = false
    @State private var useEndDate = false
    @State private var isSelecting = false
    @State private var selectedEntities: Set<EntityReference> = []

    var body: some View {
        NavigationStack {
            List {
                Section {
                    CraftSearchField(placeholder: "Search cards, nouns, reports, documents...", text: $query)
                        .submitLabel(.search)
                        .onSubmit { runSearch() }
                        .listRowInsets(EdgeInsets(top: 8, leading: 10, bottom: 8, trailing: 10))
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)

                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 8) { filterChips }
                        VStack(alignment: .leading, spacing: 8) { filterChips }
                    }
                    .listRowInsets(CommandCenterMetrics.listRowInsets)
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)

                    DisclosureGroup("Filters") {
                        TextField("Tag", text: $filters.tag)
                            .textInputAutocapitalization(.never)
                        Toggle("Pinned only", isOn: $filters.pinnedOnly)
                        Toggle("Urgent only", isOn: $filters.urgentOnly)
                        Toggle("Has attachment", isOn: $filters.hasAttachment)
                        Toggle("Linked to binder", isOn: $filters.linkedToBinder)
                        Toggle("Unresolved follow-up", isOn: $filters.unresolvedFollowUp)
                        Toggle("Include archived", isOn: $filters.includeArchived)
                        Toggle("Start date", isOn: $useStartDate)
                        if useStartDate {
                            DatePicker("From", selection: Binding(
                                get: { filters.startDate ?? Date() },
                                set: { filters.startDate = $0 }
                            ), displayedComponents: .date)
                        }
                        Toggle("End date", isOn: $useEndDate)
                        if useEndDate {
                            DatePicker("To", selection: Binding(
                                get: { filters.endDate ?? Date() },
                                set: { filters.endDate = $0 }
                            ), displayedComponents: .date)
                        }
                    }

                    Button {
                        runSearch()
                    } label: {
                        Label("Search Offline", systemImage: "magnifyingglass")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                }

                Section("Results") {
                    if model.searchResults.isEmpty {
                        EmptyStateView(
                            title: "Nothing recovered yet",
                            message: "Search can use plain words, wikilinks, names, numbers, tags, or document details.",
                            systemImage: "archivebox"
                        )
                        .listRowBackground(Color.clear)
                    } else {
                        ForEach(model.searchResults) { result in
                            resultRow(result)
                                .listRowInsets(CommandCenterMetrics.listRowInsets)
                        }
                    }
                }
            }
            .commandGroupedList()
            .navigationTitle("Search")
            .navigationDestination(for: FieldNote.self) { note in
                NoteDetailView(note: note)
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button(isSelecting ? "Clear" : "Select") {
                        isSelecting.toggle()
                        if !isSelecting { selectedEntities.removeAll() }
                    }
                }
            }
            .onChange(of: useStartDate) { _, enabled in
                filters.startDate = enabled ? Date() : nil
            }
            .onChange(of: useEndDate) { _, enabled in
                filters.endDate = enabled ? Date() : nil
            }
            .safeAreaInset(edge: .bottom) {
                BatchSelectionBar(selected: Array(selectedEntities)) {
                    selectedEntities.removeAll()
                    isSelecting = false
                }
                .padding(.horizontal, 12)
                .padding(.bottom, 6)
            }
        }
    }

    private func runSearch() {
        model.performSearch(query: query, filters: filters)
    }

    @ViewBuilder
    private var filterChips: some View {
        Toggle("Pinned", isOn: $filters.pinnedOnly)
            .toggleStyle(.button)
            .commandSelectionHaptic(trigger: filters.pinnedOnly)
        Toggle("Urgent", isOn: $filters.urgentOnly)
            .toggleStyle(.button)
            .commandSelectionHaptic(trigger: filters.urgentOnly)
        Toggle("Attachments", isOn: $filters.hasAttachment)
            .toggleStyle(.button)
            .commandSelectionHaptic(trigger: filters.hasAttachment)
        Toggle("Unresolved", isOn: $filters.unresolvedFollowUp)
            .toggleStyle(.button)
            .commandSelectionHaptic(trigger: filters.unresolvedFollowUp)
    }

    private func toggle(_ entity: EntityReference) {
        if selectedEntities.contains(entity) {
            selectedEntities.remove(entity)
        } else {
            selectedEntities.insert(entity)
        }
    }

    @ViewBuilder
    private func resultRow(_ result: SearchResult) -> some View {
        if result.entityKind == "note",
           let note = model.notes.first(where: { $0.id == result.entityID }) {
            let entity = EntityReference(kind: .note, itemID: note.id)
            selectableOrOpenRow(result: result, entity: entity, title: note.displayTitle) {
                NavigationLink(value: note) {
                    SearchResultRow(result: result)
                }
            }
        } else if let kind = EntityKind(searchIndexKind: result.entityKind) {
            let entity = EntityReference(kind: kind, itemID: result.entityID)
            selectableOrOpenRow(result: result, entity: entity, title: result.title) {
                SearchResultRow(result: result)
            }
        } else {
            SearchResultRow(result: result)
        }
    }

    @ViewBuilder
    private func selectableOrOpenRow<Content: View>(
        result: SearchResult,
        entity: EntityReference,
        title: String,
        content: () -> Content
    ) -> some View {
        if isSelecting {
            Button {
                toggle(entity)
            } label: {
                SearchResultSelectableRow(result: result, isSelected: selectedEntities.contains(entity))
            }
            .buttonStyle(.plain)
        } else {
            content()
                .recordActions(entity: entity, title: title)
        }
    }
}

private struct SearchResultSelectableRow: View {
    var result: SearchResult
    var isSelected: Bool

    var body: some View {
        HStack(spacing: 12) {
            SelectionIndicator(isSelected: isSelected)
            SearchResultRow(result: result)
        }
        .commandSelectedSurface(isSelected: isSelected)
    }
}

private struct SearchResultRow: View {
    var result: SearchResult

    var body: some View {
        VStack(alignment: .leading, spacing: CommandCenterMetrics.rowSpacing) {
            HStack(alignment: .firstTextBaseline, spacing: CommandCenterMetrics.rowSpacing) {
                HStack(alignment: .top, spacing: 10) {
                    EntityIconBadge(systemImage: icon, tint: kindTint)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(result.title)
                            .font(.headline.weight(.semibold))
                            .lineLimit(2)
                        if let kindName {
                            Text(kindName)
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                    }
                }
                Spacer()
            }

            Text(result.snippet)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .lineLimit(3)
                .fixedSize(horizontal: false, vertical: true)

            TagChipsView(tags: result.tags)
        }
        .commandDenseRowSurface(padding: 12)
    }

    private var icon: String {
        switch result.entityKind {
        case "note": return "rectangle.stack"
        case "document": return "doc.text"
        case "contact": return "person.crop.circle"
        case "application": return "building.columns"
        case "appointment": return "calendar"
        case "dailyLog": return "calendar.day.timeline.left"
        case "moodEntry": return "gauge.with.dots.needle.bottom.50percent"
        case "task": return "checkmark.square"
        case "noun": return "cube.box"
        case "nounType": return "square.stack.3d.up"
        case "report": return "doc.text.magnifyingglass"
        case "webLink": return "link.circle"
        case "emergencyCard": return "cross.case"
        default: return "note.text"
        }
    }

    private var kindTint: Color {
        EntityKind(searchIndexKind: result.entityKind)?.tintColor ?? .accentColor
    }

    private var kindName: String? {
        EntityKind(searchIndexKind: result.entityKind)?.displayName ?? result.entityKind.nilIfBlank
    }
}
