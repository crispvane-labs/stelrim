import SwiftUI

struct LibrarySearchView: View {
    @ObservedObject var libraryStore: ShortsLibraryStore
    @Binding var searchQuery: String
    @Environment(\.dismiss) private var dismiss

    private let quickOperators: [String] = [
        "AND", "OR", "NOT", "\"exact phrase\"",
        "lang:en", "lang:zh", "lang:ko", "lang:ja",
        "res:1080p", "res:4k", "fps:60",
        "theme:light", "theme:dark", "-draft"
    ]

    private var filteredItems: [ShortsLibraryItem] {
        libraryStore.search(query: searchQuery)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Search Local Shorts & Captions")
                        .font(.title2.bold())
                    Text("Supports Boolean operators (AND, OR, NOT, (...), \"phrase\", -exclude, prefix*) and qualifiers (lang:, res:, fps:, date:, theme:).")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button("Done") {
                    dismiss()
                }
                .keyboardShortcut(.cancelAction)
            }

            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.secondary)
                TextField("e.g. (tutorial OR demo) AND res:1080p -blooper", text: $searchQuery)
                    .textFieldStyle(.roundedBorder)
                    .accessibilityLabel("Boolean search query")
                if !searchQuery.isEmpty {
                    Button("Clear") {
                        searchQuery = ""
                    }
                    .buttonStyle(.bordered)
                }
            }

            // Quick Insert Search Operator chips
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(quickOperators, id: \.self) { op in
                        Button(op) {
                            appendOperator(op)
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                        .accessibilityLabel("Insert search operator \(op)")
                    }
                }
            }

            HStack {
                Text("\(filteredItems.count) of \(libraryStore.items.count) indexed Shorts")
                    .font(.caption.bold())
                    .foregroundStyle(.secondary)
                Spacer()
                if !libraryStore.items.isEmpty {
                    Button(role: .destructive) {
                        libraryStore.clearAll()
                    } label: {
                        Label("Clear Local Index", systemImage: "trash")
                            .font(.caption)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }
            }

            if filteredItems.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "doc.text.magnifyingglass")
                        .font(.system(size: 28))
                        .foregroundStyle(.secondary)
                    Text(libraryStore.items.isEmpty ? "No Indexed Shorts Yet" : "No Matching Shorts")
                        .font(.headline)
                    Text(libraryStore.items.isEmpty
                         ? "Record and save a 9:16 Short (or caption an MP4) to index it locally on your Mac."
                         : "Try adjusting your Boolean operators, qualifiers, or clearing the search query.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(24)
                .background(Color.secondary.opacity(0.08), in: RoundedRectangle(cornerRadius: 12))
            } else {
                List {
                    ForEach(filteredItems) { item in
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text(item.fileName)
                                    .font(.headline)
                                Spacer()
                                Text(item.createdDateISO)
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                                Button(role: .destructive) {
                                    libraryStore.removeItem(id: item.id)
                                } label: {
                                    Image(systemName: "xmark.circle")
                                }
                                .buttonStyle(.borderless)
                                .accessibilityLabel("Remove \(item.fileName) from local index")
                            }

                            HStack(spacing: 6) {
                                badge(item.resolution)
                                badge("\(item.fps) fps")
                                badge(item.codec)
                                badge("lang:\(item.languageCode)")
                                if let theme = item.captionTheme {
                                    badge("theme:\(theme)")
                                }
                            }

                            if !item.transcriptText.isEmpty {
                                Text(item.transcriptText)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(2)
                                    .textSelection(.enabled)
                            }
                        }
                        .padding(.vertical, 4)
                    }
                }
                .listStyle(.inset)
                .clipShape(RoundedRectangle(cornerRadius: 10))
            }
        }
        .padding(24)
        .frame(minWidth: 660, minHeight: 460)
    }

    private func badge(_ text: String) -> some View {
        Text(text)
            .font(.caption2.bold())
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(Color.accentColor.opacity(0.14), in: Capsule())
    }

    private func appendOperator(_ op: String) {
        let trimmed = searchQuery.trimmingCharacters(in: .whitespaces)
        if trimmed.isEmpty {
            searchQuery = op
        } else {
            searchQuery = "\(trimmed) \(op)"
        }
    }
}
