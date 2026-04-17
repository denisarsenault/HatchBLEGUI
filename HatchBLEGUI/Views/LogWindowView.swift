import SwiftUI

struct LogWindowView: View {
    @EnvironmentObject var logger: BLELogger

    @State private var filterLevel:    LogEntry.Level?    = nil
    @State private var filterCategory: LogEntry.Category? = nil
    @State private var searchText     = ""
    @State private var autoScroll     = true
    @State private var showCopied     = false

    private var filtered: [LogEntry] {
        logger.filtered(level: filterLevel, category: filterCategory, search: searchText)
    }

    var body: some View {
        VStack(spacing: 0) {
            // ── Toolbar ───────────────────────────────────────────────────
            LogToolbar(
                filterLevel:    $filterLevel,
                filterCategory: $filterCategory,
                searchText:     $searchText,
                autoScroll:     $autoScroll,
                showCopied:     $showCopied,
                entryCount:     filtered.count,
                totalCount:     logger.entries.count,
                onClear:        { logger.clear() },
                onCopy:         { copyToClipboard() }
            )

            Divider()

            // ── Log list ──────────────────────────────────────────────────
            ScrollViewReader { proxy in
                List(filtered) { entry in
                    LogEntryRow(entry: entry)
                        .id(entry.id)
                        .listRowSeparator(.hidden)
                        .listRowInsets(EdgeInsets(top: 1, leading: 8, bottom: 1, trailing: 8))
                }
                .listStyle(.plain)
                .font(.system(.caption, design: .monospaced))
                .onChange(of: filtered.count) { _ in
                    if autoScroll, let last = filtered.last {
                        withAnimation(.easeOut(duration: 0.15)) {
                            proxy.scrollTo(last.id, anchor: .bottom)
                        }
                    }
                }
            }

            Divider()

            // ── Status bar ────────────────────────────────────────────────
            LogStatusBar(filtered: filtered.count, total: logger.entries.count)
        }
        .navigationTitle("BLE Activity Log")
    }

    private func copyToClipboard() {
        let text = filtered
            .map { "[\($0.formattedTime)] [\($0.category.rawValue)] [\($0.level.label)] \($0.message)" }
            .joined(separator: "\n")
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        showCopied = true
        Task { try? await Task.sleep(nanoseconds: 1_500_000_000); showCopied = false }
    }
}

// MARK: - Toolbar

struct LogToolbar: View {
    @Binding var filterLevel:    LogEntry.Level?
    @Binding var filterCategory: LogEntry.Category?
    @Binding var searchText:     String
    @Binding var autoScroll:     Bool
    @Binding var showCopied:     Bool
    let entryCount: Int
    let totalCount: Int
    let onClear: () -> Void
    let onCopy:  () -> Void

    var body: some View {
        VStack(spacing: 0) {
            // Row 1: search + actions
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.secondary)
                    .font(.caption)
                TextField("Search log…", text: $searchText)
                    .textFieldStyle(.plain)
                    .font(.system(.caption, design: .monospaced))
                if !searchText.isEmpty {
                    Button { searchText = "" } label: {
                        Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                }

                Spacer()

                Toggle(isOn: $autoScroll) {
                    Label("Auto-scroll", systemImage: "arrow.down.to.line")
                        .font(.caption)
                }
                .toggleStyle(.checkbox)

                Button(action: onCopy) {
                    Label(showCopied ? "Copied!" : "Copy", systemImage: showCopied ? "checkmark" : "doc.on.doc")
                        .font(.caption)
                }
                .buttonStyle(.bordered)
                .foregroundStyle(showCopied ? .green : .primary)

                Button(action: onClear) {
                    Label("Clear", systemImage: "trash")
                        .font(.caption)
                }
                .buttonStyle(.bordered)
                .foregroundStyle(.red)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)

            Divider()

            // Row 2: level + category filters
            HStack(spacing: 4) {
                Text("Level:").font(.caption2).foregroundStyle(.secondary)
                LevelFilterChip(label: "All",  selected: filterLevel == nil)  { filterLevel = nil }
                ForEach(LogEntry.Level.allCases, id: \.self) { level in
                    LevelFilterChip(label: level.label, selected: filterLevel == level,
                                    color: levelColor(level)) { filterLevel = level }
                }

                Spacer()

                Text("Category:").font(.caption2).foregroundStyle(.secondary)
                LevelFilterChip(label: "All", selected: filterCategory == nil) { filterCategory = nil }
                ForEach(LogEntry.Category.allCases, id: \.self) { cat in
                    LevelFilterChip(label: cat.rawValue, selected: filterCategory == cat) { filterCategory = cat }
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
        }
        .background(Color(NSColor.controlBackgroundColor))
    }

    private func levelColor(_ level: LogEntry.Level) -> Color {
        switch level {
        case .debug:   return .secondary
        case .info:    return .blue
        case .warning: return .orange
        case .error:   return .red
        }
    }
}

// MARK: - Filter Chip

struct LevelFilterChip: View {
    let label: String
    let selected: Bool
    var color: Color = .blue
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(label)
                .font(.caption2)
                .fontWeight(selected ? .semibold : .regular)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(selected ? color.opacity(0.15) : Color.clear)
                .foregroundStyle(selected ? color : .secondary)
                .clipShape(Capsule())
                .overlay(Capsule().strokeBorder(selected ? color.opacity(0.4) : Color.clear, lineWidth: 0.5))
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Log Entry Row

struct LogEntryRow: View {
    let entry: LogEntry

    private var levelColor: Color {
        switch entry.level {
        case .debug:   return Color(NSColor.secondaryLabelColor)
        case .info:    return .blue
        case .warning: return .orange
        case .error:   return .red
        }
    }

    private var rowBackground: Color {
        switch entry.level {
        case .error:   return Color.red.opacity(0.06)
        case .warning: return Color.orange.opacity(0.04)
        default:       return Color.clear
        }
    }

    var body: some View {
        HStack(alignment: .center, spacing: 0) {
            // Timestamp
            Text(entry.formattedTime)
                .foregroundStyle(Color(NSColor.tertiaryLabelColor))
                .frame(width: 88, alignment: .leading)

            // Level badge
            Text(entry.level.label)
                .foregroundStyle(levelColor)
                .frame(width: 56, alignment: .leading)

            // Category badge
            Text(entry.category.rawValue)
                .foregroundStyle(Color(NSColor.secondaryLabelColor))
                .frame(width: 48, alignment: .leading)

            // Message
            Text(entry.message)
                .foregroundStyle(Color(NSColor.labelColor))
                .frame(maxWidth: .infinity, alignment: .leading)
                .lineLimit(2)
                .truncationMode(.tail)
        }
        .padding(.vertical, 1.5)
        .padding(.horizontal, 4)
        .background(rowBackground)
        .clipShape(RoundedRectangle(cornerRadius: 2))
        .textSelection(.enabled)
    }
}

// MARK: - Status Bar

struct LogStatusBar: View {
    let filtered: Int
    let total: Int

    var body: some View {
        HStack {
            Circle()
                .fill(Color.green)
                .frame(width: 6, height: 6)

            Text("Showing \(filtered) of \(total) entries")
                .font(.caption2)
                .foregroundStyle(.secondary)

            Spacer()

            Text("BLE Activity Log")
                .font(.caption2)
                .foregroundStyle(Color(NSColor.tertiaryLabelColor))
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 5)
        .background(Color(NSColor.controlBackgroundColor))
    }
}
