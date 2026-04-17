import CoreBluetooth
import Foundation

// MARK: - GATT UUIDs (custom 128-bit — stand-ins for real Hatch UUIDs)

enum HatchUUID {
    static let deviceService        = CBUUID(string: "5C853210-4A56-11EE-BE56-0242AC120002")
    static let audioControl         = CBUUID(string: "5C853211-4A56-11EE-BE56-0242AC120002")
    static let lightControl         = CBUUID(string: "5C853212-4A56-11EE-BE56-0242AC120002")
    static let deviceState          = CBUUID(string: "5C853213-4A56-11EE-BE56-0242AC120002")
    static let firmwareVersion      = CBUUID(string: "5C853214-4A56-11EE-BE56-0242AC120002")
    static let otaControl           = CBUUID(string: "5C853215-4A56-11EE-BE56-0242AC120002")
    static let otaData              = CBUUID(string: "5C853216-4A56-11EE-BE56-0242AC120002")
    static let wifiProvisioning     = CBUUID(string: "5C853217-4A56-11EE-BE56-0242AC120002")
    static let allServiceUUIDs: [CBUUID] = [deviceService]
}

// MARK: - Command Opcodes

enum AudioCommand:  UInt8 { case setVolume = 0x01; case setSound = 0x02; case play = 0x03; case stop = 0x04 }
enum LightCommand:  UInt8 { case setRGB = 0x10; case setBrightness = 0x11; case off = 0x13 }
enum OTACommand:    UInt8 { case begin = 0x20; case complete = 0x21; case abort = 0x22; case queryOffset = 0x23 }
enum WifiCommand:   UInt8 { case sendCredentials = 0x30 }

// MARK: - Device Model

struct HatchDevice: Identifiable {
    let id                  : UUID
    let peripheral          : CBPeripheral
    var name                : String
    var rssi                : Int
    var firmwareVersion     : FirmwareVersion?
    var discoveredAt        : Date

    init(peripheral: CBPeripheral, rssi: Int) {
        self.id             = peripheral.identifier
        self.peripheral     = peripheral
        self.name           = peripheral.name ?? "Hatch Device"
        self.rssi           = rssi
        self.discoveredAt   = Date()
    }

    var signalQuality: String {
        switch rssi {
        case -50...0:       return "Excellent"
        case -70 ... -51:   return "Good"
        case -85 ... -71:   return "Fair"
        default:            return "Poor"
        }
    }
}

// MARK: - Firmware Version

struct FirmwareVersion: Comparable, CustomStringConvertible {
    let major: UInt8; let minor: UInt8; let patch: UInt8
    var description: String { "\(major).\(minor).\(patch)" }

    init?(data: Data) {
        guard data.count >= 3 else { return nil }
        major = data[0]; minor = data[1]; patch = data[2]
    }
    init(major: UInt8, minor: UInt8, patch: UInt8) {
        self.major = major; self.minor = minor; self.patch = patch
    }
    static func < (lhs: FirmwareVersion, rhs: FirmwareVersion) -> Bool {
        if lhs.major != rhs.major { return lhs.major < rhs.major }
        if lhs.minor != rhs.minor { return lhs.minor < rhs.minor }
        return lhs.patch < rhs.patch
    }
}

// MARK: - Device State Payload (from notify characteristic)

struct DeviceStatePayload {
    let isPlaying: Bool
    let volume: UInt8
    let brightness: UInt8
    let red: UInt8; let green: UInt8; let blue: UInt8
    let timerRemaining: UInt32

    init?(data: Data) {
        guard data.count >= 8 else { return nil }
        isPlaying       = data[0] != 0
        volume          = data[1]
        brightness      = data[2]
        red             = data[3]; green = data[4]; blue = data[5]
        timerRemaining  = UInt32(data[6]) | UInt32(data[7]) << 8
    }
}

// MARK: - Data Helpers

extension Data {
    static func hatchCommand(opcode: UInt8, payload: [UInt8] = []) -> Data {
        Data([opcode] + payload)
    }

    static func wifiCredentials(ssid: String, password: String) -> Data {
        var data = Data([WifiCommand.sendCredentials.rawValue])
        func appendTLV(tag: UInt8, value: String) {
            guard let bytes = value.data(using: .utf8) else { return }
            data.append(tag); data.append(UInt8(bytes.count)); data.append(contentsOf: bytes)
        }
        appendTLV(tag: 0x01, value: ssid)
        appendTLV(tag: 0x02, value: password)
        return data
    }
}
