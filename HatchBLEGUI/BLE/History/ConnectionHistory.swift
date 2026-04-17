import Foundation

// MARK: - ConnectionEvent

struct ConnectionEvent: Identifiable, Codable {
    enum Kind: String, Codable {
        case connected    = "connected"
        case disconnected = "disconnected"
        case dropped      = "dropped"       // unexpected disconnect
        case reconnected  = "reconnected"
        case otaStarted   = "ota_started"
        case otaComplete  = "ota_complete"
        case otaFailed    = "ota_failed"
        case provisioned  = "provisioned"

        var symbol: String {
            switch self {
            case .connected:    return "checkmark.circle"
            case .disconnected: return "circle.slash"
            case .dropped:      return "exclamationmark.triangle"
            case .reconnected:  return "arrow.clockwise.circle"
            case .otaStarted:   return "arrow.down.circle"
            case .otaComplete:  return "checkmark.seal"
            case .otaFailed:    return "xmark.seal"
            case .provisioned:  return "wifi"
            }
        }

        var isError: Bool {
            self == .dropped || self == .otaFailed
        }
    }

    let id           : UUID
    let deviceName   : String
    let deviceID     : UUID
    let kind         : Kind
    let timestamp    : Date
    var detail       : String?  // e.g. firmware version, IP address, error message
    var duration     : TimeInterval?  // for disconnected/dropped — how long were we connected

    init(deviceName: String, deviceID: UUID, kind: Kind, detail: String? = nil) {
        self.id         = UUID()
        self.deviceName = deviceName
        self.deviceID   = deviceID
        self.kind       = kind
        self.timestamp  = Date()
        self.detail     = detail
    }

    var formattedTime: String {
        let f = DateFormatter()
        f.dateStyle = .short
        f.timeStyle = .medium
        return f.string(from: timestamp)
    }

    var formattedDuration: String? {
        guard let d = duration else { return nil }
        let mins = Int(d) / 60
        let secs = Int(d) % 60
        return mins > 0 ? "\(mins)m \(secs)s" : "\(secs)s"
    }
}

// MARK: - RSSI Sample (for Charts)

struct RSSISample: Identifiable {
    let id        = UUID()
    let timestamp : Date
    let rssi      : Int
    let deviceID  : UUID
}

// MARK: - ConnectionHistoryManager

@MainActor
final class ConnectionHistoryManager: ObservableObject {

    static let shared = ConnectionHistoryManager()
    private init() { load() }

    // MARK: Published

    @Published var events      : [ConnectionEvent]  = []
    @Published var rssiSamples : [RSSISample]       = []   // last 120 samples per device

    // MARK: Constants

    private let maxEvents      = 500
    private let maxRSSISamples = 120   // 2 minutes at 1Hz
    private let storageKey     = "com.hawksnest.hatchblegui.connection_history"

    // MARK: - Event recording

    func record(_ kind: ConnectionEvent.Kind, device: HatchDevice, detail: String? = nil) {
        var event = ConnectionEvent(deviceName: device.name, deviceID: device.id,
                                    kind: kind, detail: detail)
        // Compute session duration for disconnect events
        if kind == .disconnected || kind == .dropped {
            if let last = lastConnectEvent(for: device.id) {
                event.duration = Date().timeIntervalSince(last.timestamp)
            }
        }
        events.append(event)
        trim()
        save()
        BLELogger.shared.debug(.system, "History: \(kind.rawValue) — \(device.name)")
    }

    func recordRSSI(_ rssi: Int, deviceID: UUID) {
        let sample = RSSISample(timestamp: Date(), rssi: rssi, deviceID: deviceID)
        rssiSamples.append(sample)
        // Keep only last maxRSSISamples per device
        let deviceSamples = rssiSamples.filter { $0.deviceID == deviceID }
        if deviceSamples.count > maxRSSISamples {
            let excess = deviceSamples.count - maxRSSISamples
            rssiSamples.removeAll { s in
                s.deviceID == deviceID && deviceSamples.prefix(excess).contains(where: { $0.id == s.id })
            }
        }
    }

    // MARK: - Queries

    func events(for deviceID: UUID) -> [ConnectionEvent] {
        events.filter { $0.deviceID == deviceID }
    }

    func rssiSamples(for deviceID: UUID) -> [RSSISample] {
        rssiSamples.filter { $0.deviceID == deviceID }
    }

    func totalConnectedTime(for deviceID: UUID) -> TimeInterval {
        events(for: deviceID)
            .compactMap { $0.duration }
            .reduce(0, +)
    }

    func sessionCount(for deviceID: UUID) -> Int {
        events(for: deviceID).filter { $0.kind == .connected }.count
    }

    func clearHistory(for deviceID: UUID? = nil) {
        if let id = deviceID {
            events.removeAll { $0.deviceID == id }
            rssiSamples.removeAll { $0.deviceID == id }
        } else {
            events.removeAll()
            rssiSamples.removeAll()
        }
        save()
    }

    // MARK: - Private

    private func lastConnectEvent(for deviceID: UUID) -> ConnectionEvent? {
        events(for: deviceID).last { $0.kind == .connected || $0.kind == .reconnected }
    }

    private func trim() {
        if events.count > maxEvents {
            events.removeFirst(events.count - maxEvents)
        }
    }

    // MARK: Persistence (simple JSON to UserDefaults)

    private func save() {
        guard let data = try? JSONEncoder().encode(events) else { return }
        UserDefaults.standard.set(data, forKey: storageKey)
    }

    private func load() {
        guard let data = UserDefaults.standard.data(forKey: storageKey),
              let decoded = try? JSONDecoder().decode([ConnectionEvent].self, from: data)
        else { return }
        events = decoded
    }
}
