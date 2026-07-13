import SwiftUI

struct NewTabView: View {
    @EnvironmentObject private var browser: BrowserStore
    @ObservedObject var tab: BrowserTab

    @AppStorage("helium.newTab.shortcuts") private var savedShortcuts = ""
    @State private var customShortcuts: [QuickLink] = []
    @State private var isAddingShortcut = false
    @State private var isCustomizing = false
    @State private var editingShortcutID: UUID?
    @State private var shortcutName = ""
    @State private var shortcutAddress = ""

    var body: some View {
        GeometryReader { proxy in
            ScrollView {
                shortcutGrid(width: proxy.size.width)
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: proxy.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
            .overlay(alignment: .bottomTrailing) {
                Button { isCustomizing = true } label: {
                    Image(systemName: "pencil")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(HeliumTheme.primaryText)
                        .frame(width: 32, height: 32)
                        .background(HeliumTheme.accent, in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Customize this page")
                .padding(14)
            }
        }
        .background(HeliumTheme.content)
        .onAppear { restoreShortcuts() }
        .onChange(of: savedShortcuts) { _, _ in restoreShortcuts(force: true) }
        .sheet(isPresented: $isAddingShortcut) {
            shortcutEditor
                .presentationDetents([.height(310)])
                .presentationBackground(HeliumTheme.raised)
        }
        .sheet(isPresented: $isCustomizing) {
            NewTabCustomizationView()
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
    }

    @ViewBuilder
    private func shortcutGrid(width: CGFloat) -> some View {
        let count = width >= 760 ? 6 : width >= 500 ? 4 : 3
        let itemWidth: CGFloat = 96
        let spacing: CGFloat = 12
        let columns = Array(repeating: GridItem(.fixed(itemWidth), spacing: spacing), count: count)

        if customShortcuts.isEmpty {
            Button(action: presentShortcutEditor) {
                ShortcutLabel(title: "Add shortcut", symbol: "plus")
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Add shortcut")
        } else {
            LazyVGrid(columns: columns, spacing: 24) {
                ForEach(customShortcuts) { shortcut in
                    shortcutButton(shortcut)
                }

                Button(action: presentShortcutEditor) {
                    ShortcutLabel(title: "Add shortcut", symbol: "plus")
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Add shortcut")
            }
            .frame(maxWidth: (CGFloat(count) * itemWidth) + (CGFloat(count - 1) * spacing))
            .padding(.horizontal, 16)
        }
    }

    private func shortcutButton(_ shortcut: QuickLink) -> some View {
        Button {
            browser.navigate(shortcut.address, in: tab)
        } label: {
            ShortcutLabel(title: shortcut.title, symbol: "globe")
        }
        .buttonStyle(.plain)
        .accessibilityLabel(shortcut.title)
        .contextMenu {
            Button("Edit Shortcut", systemImage: "pencil") {
                presentShortcutEditor(shortcut)
            }
            Button("Delete Shortcut", systemImage: "trash", role: .destructive) {
                deleteShortcut(shortcut.id)
            }
        }
    }

    private var shortcutEditor: some View {
        NavigationStack {
            Form {
                TextField("Name", text: $shortcutName)
                    .textInputAutocapitalization(.words)
                    .autocorrectionDisabled()
                TextField("URL", text: $shortcutAddress)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .keyboardType(.URL)
            }
            .scrollContentBackground(.hidden)
            .background(HeliumTheme.raised)
            .navigationTitle(editingShortcutID == nil ? "Add shortcut" : "Edit shortcut")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { isAddingShortcut = false }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(editingShortcutID == nil ? "Add" : "Save", action: addShortcut)
                        .disabled(!canAddShortcut)
                }
            }
        }
        .environment(\.colorScheme, .dark)
    }

    private var canAddShortcut: Bool {
        !shortcutName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
            !shortcutAddress.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private func presentShortcutEditor() {
        editingShortcutID = nil
        shortcutName = ""
        shortcutAddress = ""
        isAddingShortcut = true
    }

    private func presentShortcutEditor(_ shortcut: QuickLink) {
        editingShortcutID = shortcut.id
        shortcutName = shortcut.title
        shortcutAddress = shortcut.address
        isAddingShortcut = true
    }

    private func addShortcut() {
        guard canAddShortcut else { return }
        let updated = QuickLink(
            id: editingShortcutID ?? UUID(),
            title: shortcutName.trimmingCharacters(in: .whitespacesAndNewlines),
            address: shortcutAddress.trimmingCharacters(in: .whitespacesAndNewlines)
        )
        if let editingShortcutID,
           let index = customShortcuts.firstIndex(where: { $0.id == editingShortcutID }) {
            customShortcuts[index] = updated
        } else {
            customShortcuts.append(updated)
        }
        saveShortcuts()
        isAddingShortcut = false
        editingShortcutID = nil
    }

    private func deleteShortcut(_ id: UUID) {
        customShortcuts.removeAll { $0.id == id }
        saveShortcuts()
    }

    private func restoreShortcuts(force: Bool = false) {
        guard (customShortcuts.isEmpty || force),
              let data = savedShortcuts.data(using: .utf8),
              let decoded = try? JSONDecoder().decode([QuickLink].self, from: data) else {
            return
        }
        customShortcuts = decoded
    }

    private func saveShortcuts() {
        guard let data = try? JSONEncoder().encode(customShortcuts),
              let value = String(data: data, encoding: .utf8) else { return }
        savedShortcuts = value
    }
}

private struct ShortcutLabel: View {
    let title: String
    let symbol: String

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: symbol)
                .font(.system(size: 18, weight: .regular))
                .foregroundStyle(HeliumTheme.primaryText)
                .frame(width: 40, height: 40)
                .background(
                    HeliumTheme.tile,
                    in: RoundedRectangle(cornerRadius: 7, style: .continuous)
                )

            Text(title)
                .font(.system(size: 12.5))
                .foregroundStyle(HeliumTheme.primaryText)
                .lineLimit(1)
                .truncationMode(.tail)
                .frame(width: 96)
        }
        .contentShape(Rectangle())
    }
}

struct QuickLink: Codable, Identifiable, Equatable {
    let id: UUID
    var title: String
    var address: String

    init(id: UUID = UUID(), title: String, address: String) {
        self.id = id
        self.title = title
        self.address = address
    }
}

struct NewTabCustomizationView: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage("helium.newTab.shortcuts") private var savedShortcuts = ""
    @State private var shortcuts: [QuickLink] = []
    @State private var isShowingEditor = false
    @State private var editingID: UUID?
    @State private var name = ""
    @State private var address = ""

    var body: some View {
        NavigationStack {
            List {
                Section {
                    if shortcuts.isEmpty {
                        ContentUnavailableView(
                            "No shortcuts",
                            systemImage: "square.grid.2x2",
                            description: Text("Add sites to the clean Helium new-tab page.")
                        )
                    } else {
                        ForEach(shortcuts) { shortcut in
                            Button {
                                beginEditing(shortcut)
                            } label: {
                                HStack(spacing: 11) {
                                    Image(systemName: "globe")
                                        .foregroundStyle(HeliumTheme.secondaryText)
                                        .frame(width: 24)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(shortcut.title)
                                            .foregroundStyle(HeliumTheme.primaryText)
                                        Text(shortcut.address)
                                            .font(.caption)
                                            .foregroundStyle(HeliumTheme.secondaryText)
                                            .lineLimit(1)
                                    }
                                }
                            }
                            .buttonStyle(.plain)
                            .swipeActions {
                                Button(role: .destructive) {
                                    delete(shortcut.id)
                                } label: {
                                    Label("Delete", systemImage: "trash")
                                }
                            }
                        }
                        .onDelete(perform: delete)
                        .onMove(perform: move)
                    }
                } header: {
                    Text("Shortcuts")
                } footer: {
                    Text("Drag while editing to match Helium’s shortcut order.")
                }

                Section {
                    Button {
                        beginAdding()
                    } label: {
                        Label("Add shortcut", systemImage: "plus")
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(HeliumTheme.window)
            .navigationTitle("Customize New Tab")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { dismiss() }
                }
                ToolbarItem(placement: .primaryAction) {
                    EditButton()
                }
            }
            .onAppear(perform: restore)
            .sheet(isPresented: $isShowingEditor) {
                editor
                    .presentationDetents([.height(310)])
                    .presentationBackground(HeliumTheme.raised)
            }
        }
    }

    private var editor: some View {
        NavigationStack {
            Form {
                TextField("Name", text: $name)
                    .textInputAutocapitalization(.words)
                    .autocorrectionDisabled()
                TextField("URL", text: $address)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .keyboardType(.URL)
            }
            .scrollContentBackground(.hidden)
            .background(HeliumTheme.raised)
            .navigationTitle(editingID == nil ? "Add shortcut" : "Edit shortcut")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { isShowingEditor = false }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: saveDraft)
                        .disabled(!canSave)
                }
            }
        }
    }

    private var canSave: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
            !address.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private func beginAdding() {
        editingID = nil
        name = ""
        address = ""
        isShowingEditor = true
    }

    private func beginEditing(_ shortcut: QuickLink) {
        editingID = shortcut.id
        name = shortcut.title
        address = shortcut.address
        isShowingEditor = true
    }

    private func saveDraft() {
        guard canSave else { return }
        let shortcut = QuickLink(
            id: editingID ?? UUID(),
            title: name.trimmingCharacters(in: .whitespacesAndNewlines),
            address: address.trimmingCharacters(in: .whitespacesAndNewlines)
        )
        if let editingID,
           let index = shortcuts.firstIndex(where: { $0.id == editingID }) {
            shortcuts[index] = shortcut
        } else {
            shortcuts.append(shortcut)
        }
        persist()
        isShowingEditor = false
    }

    private func delete(_ offsets: IndexSet) {
        shortcuts.remove(atOffsets: offsets)
        persist()
    }

    private func delete(_ id: UUID) {
        shortcuts.removeAll { $0.id == id }
        persist()
    }

    private func move(from source: IndexSet, to destination: Int) {
        shortcuts.move(fromOffsets: source, toOffset: destination)
        persist()
    }

    private func restore() {
        guard let data = savedShortcuts.data(using: .utf8),
              let decoded = try? JSONDecoder().decode([QuickLink].self, from: data) else {
            shortcuts = []
            return
        }
        shortcuts = decoded
    }

    private func persist() {
        guard let data = try? JSONEncoder().encode(shortcuts),
              let string = String(data: data, encoding: .utf8) else { return }
        savedShortcuts = string
    }
}
