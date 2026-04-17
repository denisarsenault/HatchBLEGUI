import Foundation

struct LogEntry: Identifiable {

    enum Level: String, CaseIterable {
        case debug   = "debug"
        case info    = "info"
        case warning = "warning"
        case error   = "error"

        var label: String { rawValue.uppercased() }

        var symbol: String {
            switch self {
            case .debug:   return "⬜"
            case .info:    return "🔵"
            case .warning: return "🟡"
            case .error:   return "🔴"
            }
        }
    }

    enum Category: String, CaseIterable {
        case ble      = "BLE"
        case queue    = "QUEUE"
        case ota      = "OTA"
        case wifi     = "WIFI"
        case ui       = "UI"
        case system   = "SYS"
    }

    let id         = UUID()
    let timestamp  : Date
    let level      : Level
    let category   : Category
    let message    : String

    init(level: Level, category: Category, message: String) {
        self.timestamp = Date()
        self.level     = level
        self.category  = category
        self.message   = message
    }

    var formattedTime: String {
        let f = DateFormatter()
        f.dateFormat = "HH:mm:ss.SSS"
        return f.string(from: timestamp)
    }
}
