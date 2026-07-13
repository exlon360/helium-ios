import QuickLook
import SwiftUI

enum LibrarySection: String, CaseIterable, Identifiable {
    case history = "History"
    case downloads = "Downloads"
    case bookmarks = "Bookmarks"

    var id: String { rawValue }
}

struct LibraryView: View {
    @EnvironmentObject private var browser: BrowserStore
    @Environment(\.dismiss) private var dismiss
    @State private var selection: LibrarySection
    @State private var previewedDownload: BrowserDownloadRecord?

    init(initialSection: LibrarySection = .history) {
        _selection = State(initialValue: initialSection)
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            sectionPicker
            Rectangle().fill(HeliumTheme.border).frame(height: 1)
            content
        }
        .background(HeliumTheme.window)
        .onAppear { browser.refreshDownloads() }
        .sheet(item: $previewedDownload) { record in
            if let url = browser.downloadURL(for: record) {
                DownloadPreviewSheet(url: url)
            }
        }
    }

    private var header: some View {
        HStack {
            Text("Helium Library")
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(HeliumTheme.primaryText)
            Spacer()
            if selection == .history, !browser.history.isEmpty {
                Button("Clear") { browser.clearHistory() }
                    .font(.system(size: 13))
                    .foregroundStyle(HeliumTheme.focus)
            }
            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 12, weight: .semibold))
                    .frame(width: 30, height: 30)
                    .background(HeliumTheme.raised, in: Circle())
            }
            .accessibilityLabel("Close")
        }
        .padding(.horizontal, 16)
        .frame(height: 52)
    }

    private var sectionPicker: some View {
        HStack(spacing: 4) {
            ForEach(LibrarySection.allCases) { section in
                Button {
                    selection = section
                } label: {
                    Text(section.rawValue)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(selection == section ? HeliumTheme.primaryText : HeliumTheme.secondaryText)
                        .padding(.horizontal, 14)
                        .frame(height: 30)
                        .background(
                            selection == section ? HeliumTheme.selected : Color.clear,
                            in: RoundedRectangle(cornerRadius: 6, style: .continuous)
                        )
                }
                .buttonStyle(.plain)
            }
            Spacer()
        }
        .padding(.horizontal, 12)
        .padding(.bottom, 10)
    }

    @ViewBuilder
    private var content: some View {
        switch selection {
        case .bookmarks:
            if browser.bookmarks.isEmpty {
                emptyState(title: "No bookmarks", detail: "Bookmark a page from the Helium menu.", icon: "star")
            } else {
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(Array(browser.bookmarks.enumerated()), id: \.element.id) { index, bookmark in
                            libraryRow(title: bookmark.title, url: bookmark.url, detail: nil) {
                                browser.deleteBookmarks(at: IndexSet(integer: index))
                            }
                        }
                    }
                    .padding(10)
                }
            }
        case .history:
            if browser.history.isEmpty {
                emptyState(title: "No history", detail: "Private tabs never appear here.", icon: "clock")
            } else {
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(Array(browser.history.enumerated()), id: \.element.id) { index, entry in
                            libraryRow(
                                title: entry.title,
                                url: entry.url,
                                detail: entry.lastVisitedAt.formatted(date: .abbreviated, time: .shortened)
                            ) {
                                browser.deleteHistory(at: IndexSet(integer: index))
                            }
                        }
                    }
                    .padding(10)
                }
            }
        case .downloads:
            if browser.downloads.isEmpty {
                emptyState(
                    title: "No downloads",
                    detail: "Files you download appear here and in Helium's Downloads folder.",
                    icon: "arrow.down.circle"
                )
            } else {
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(browser.downloads) { download in
                            downloadRow(download)
                        }
                    }
                    .padding(10)
                }
            }
        }
    }

    private func downloadRow(_ download: BrowserDownloadRecord) -> some View {
        HStack(spacing: 10) {
            Button {
                guard browser.downloadURL(for: download) != nil else {
                    browser.refreshDownloads()
                    return
                }
                previewedDownload = download
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: "doc")
                        .font(.system(size: 13))
                        .foregroundStyle(HeliumTheme.secondaryText)
                        .frame(width: 22)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(download.filename)
                            .font(.system(size: 13))
                            .foregroundStyle(HeliumTheme.primaryText)
                            .lineLimit(1)
                        Text(downloadDetail(download))
                            .font(.system(size: 11))
                            .foregroundStyle(HeliumTheme.secondaryText)
                            .lineLimit(1)
                    }
                    Spacer()
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Open \(download.filename)")

            if let url = browser.downloadURL(for: download) {
                ShareLink(item: url) {
                    Image(systemName: "square.and.arrow.up")
                        .font(.system(size: 12))
                        .foregroundStyle(HeliumTheme.secondaryText)
                        .frame(width: 28, height: 28)
                }
                .accessibilityLabel("Share \(download.filename)")
            }

            Button(role: .destructive) {
                browser.deleteDownload(download)
            } label: {
                Image(systemName: "trash")
                    .font(.system(size: 12))
                    .foregroundStyle(HeliumTheme.secondaryText)
                    .frame(width: 28, height: 28)
            }
            .accessibilityLabel("Delete \(download.filename)")
        }
        .padding(.horizontal, 10)
        .frame(height: 52)
        .background(HeliumTheme.raised)
        .overlay(alignment: .bottom) {
            Rectangle().fill(HeliumTheme.border).frame(height: 1)
        }
    }

    private func downloadDetail(_ download: BrowserDownloadRecord) -> String {
        let date = download.completedAt.formatted(date: .abbreviated, time: .shortened)
        guard let byteCount = download.byteCount else { return date }
        return "\(ByteCountFormatter.string(fromByteCount: byteCount, countStyle: .file)) · \(date)"
    }

    private func libraryRow(
        title: String,
        url: URL,
        detail: String?,
        delete: @escaping () -> Void
    ) -> some View {
        HStack(spacing: 10) {
            Button {
                if let tab = browser.selectedTab {
                    browser.navigate(url.absoluteString, in: tab)
                }
                dismiss()
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: "globe")
                        .font(.system(size: 13))
                        .foregroundStyle(HeliumTheme.secondaryText)
                        .frame(width: 22)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(title)
                            .font(.system(size: 13))
                            .foregroundStyle(HeliumTheme.primaryText)
                            .lineLimit(1)
                        Text(detail ?? (url.host(percentEncoded: false) ?? url.absoluteString))
                            .font(.system(size: 11))
                            .foregroundStyle(HeliumTheme.secondaryText)
                            .lineLimit(1)
                    }
                    Spacer()
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Button(role: .destructive, action: delete) {
                Image(systemName: "trash")
                    .font(.system(size: 12))
                    .foregroundStyle(HeliumTheme.secondaryText)
                    .frame(width: 28, height: 28)
            }
            .accessibilityLabel("Delete (title)")
        }
        .padding(.horizontal, 10)
        .frame(height: 52)
        .background(HeliumTheme.raised)
        .overlay(alignment: .bottom) {
            Rectangle().fill(HeliumTheme.border).frame(height: 1)
        }
    }

    private func emptyState(title: String, detail: String, icon: String) -> some View {
        VStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 28, weight: .light))
                .foregroundStyle(HeliumTheme.secondaryText)
            Text(title)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(HeliumTheme.primaryText)
            Text(detail)
                .font(.system(size: 13))
                .foregroundStyle(HeliumTheme.secondaryText)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

private struct DownloadPreviewSheet: View {
    @Environment(\.dismiss) private var dismiss
    let url: URL

    var body: some View {
        NavigationStack {
            QuickLookPreview(url: url)
                .ignoresSafeArea(edges: .bottom)
                .navigationTitle(url.lastPathComponent)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { dismiss() }
                    }
                }
        }
    }
}

private struct QuickLookPreview: UIViewControllerRepresentable {
    let url: URL

    func makeCoordinator() -> Coordinator {
        Coordinator(url: url)
    }

    func makeUIViewController(context: Context) -> QLPreviewController {
        let controller = QLPreviewController()
        controller.dataSource = context.coordinator
        return controller
    }

    func updateUIViewController(_ controller: QLPreviewController, context: Context) {
        context.coordinator.url = url
        controller.reloadData()
    }

    final class Coordinator: NSObject, QLPreviewControllerDataSource {
        var url: URL

        init(url: URL) {
            self.url = url
        }

        func numberOfPreviewItems(in controller: QLPreviewController) -> Int { 1 }

        func previewController(
            _ controller: QLPreviewController,
            previewItemAt index: Int
        ) -> QLPreviewItem {
            url as NSURL
        }
    }
}

struct ClearBrowsingDataView: View {
    @EnvironmentObject private var browser: BrowserStore
    @Environment(\.dismiss) private var dismiss
    @State private var clearHistory = true
    @State private var clearSiteData = true
    @State private var isClearing = false
    @State private var didClear = false

    var body: some View {
        NavigationStack {
            Form {
                Section("Data to remove") {
                    Toggle("Browsing history", isOn: $clearHistory)
                    Toggle("Cookies, cache, and site data", isOn: $clearSiteData)
                }

                Section {
                    Text("Bookmarks, saved tab groups, and browser settings are kept.")
                        .font(.footnote)
                        .foregroundStyle(HeliumTheme.secondaryText)
                }

                if didClear {
                    Label("Browsing data deleted", systemImage: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                }
            }
            .scrollContentBackground(.hidden)
            .background(HeliumTheme.window)
            .navigationTitle("Delete Browsing Data")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Delete", role: .destructive) {
                        Task { await deleteData() }
                    }
                    .disabled(isClearing || (!clearHistory && !clearSiteData))
                }
            }
        }
    }

    @MainActor
    private func deleteData() async {
        isClearing = true
        if clearHistory { browser.clearHistory() }
        if clearSiteData { await browser.clearWebsiteData() }
        isClearing = false
        didClear = true
        try? await Task.sleep(for: .milliseconds(450))
        dismiss()
    }
}

struct AboutHeliumView: View {
    @Environment(\.dismiss) private var dismiss

    private var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
    }

    private var build: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "1"
    }

    var body: some View {
        VStack(spacing: 14) {
            Image("HeliumMark")
                .resizable()
                .scaledToFit()
                .frame(width: 74, height: 74)
                .accessibilityHidden(true)
            Text("Helium")
                .font(.system(size: 24, weight: .semibold))
            Text("Version \(version) (\(build))")
                .font(.system(size: 13))
                .foregroundStyle(HeliumTheme.secondaryText)
            Text("A Helium-inspired browser shell for iOS and iPadOS, powered by WebKit.")
                .font(.system(size: 13))
                .multilineTextAlignment(.center)
                .foregroundStyle(HeliumTheme.secondaryText)
                .frame(maxWidth: 320)
            Button("Done") { dismiss() }
                .buttonStyle(.borderedProminent)
                .padding(.top, 4)
        }
        .padding(28)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(HeliumTheme.window)
    }
}
