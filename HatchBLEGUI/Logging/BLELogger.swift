import Foundation
import AppKit

@MainActor
final class BLELogger: ObservableObject {

    static let shared = BLELogger()
    private init() {}

    @Published var entries: [LogEntry] = []

    private let maxEntries = 2000

    // MARK: - Core log method

    func log(_ level: LogEntry.Level, _ category: LogEntry.Category, _ message: String) {
        let entry = LogEntry(level: level, category: category, message: message)
        entries.append(entry)
        if entries.count > maxEntries {
            entries.removeFirst(entries.count - maxEntries)
        }
        // Mirror to Xcode console with a clean format
        print("[\(entry.formattedTime)] [\(category.rawValue)] [\(level.label)] \(message)")
    }

    // MARK: - Convenience wrappers

    func debug(_ cat: LogEntry.Category, _ msg: String) { log(.debug, cat, msg) }
    func info (_ cat: LogEntry.Category, _ msg: String) { log(.info,  cat, msg) }
    func warn (_ cat: LogEntry.Category, _ msg: String) { log(.warning, cat, msg) }
    func error(_ cat: LogEntry.Category, _ msg: String) { log(.error, cat, msg) }

    // MARK: - Utility

    func clear() {
        entries.removeAll()
        info(.system, "Log cleared")
    }

    func exportText() -> String {
        entries.map { "[\($0.formattedTime)] [\($0.category.rawValue)] [\($0.level.label)] \($0.message)" }
               .joined(separator: "\n")
    }

    // Filtered view for UI
    func filtered(level: LogEntry.Level?, category: LogEntry.Category?, search: String) -> [LogEntry] {
        entries.filter { entry in
            let levelOK    = level    == nil || entry.level    == level
            let catOK      = category == nil || entry.category == category
            let searchOK   = search.isEmpty  || entry.message.localizedCaseInsensitiveContains(search)
                                             || entry.category.rawValue.localizedCaseInsensitiveContains(search)
            return levelOK && catOK && searchOK
        }
    }
}
