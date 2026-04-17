import Foundation
import Combine

// MARK: - SimulatedDevice
//
// Represents one virtual Hatch peripheral during simulator mode.
// Publishes DeviceStatePayload updates on a timer to simulate the
// notify characteristic the real hardware would push.

@MainActor
final class SimulatedDevice: ObservableObject, Identifiable {

    let id = UUID()
    var name: String
    var rssi: Int

    // Mutable playback state — mutated by simulator commands
    @Published var isPlaying:   Bool   = false
    @Published var volume:      UInt8  = 50
    @Published var brightness:  UInt8  = 80
    @Published var red:         UInt8  = 255
    @Published var green:       UInt8  = 140
    @Published var blue:        UInt8  = 0
    @Published var timerLeft:   UInt32 = 0

    var firmwareVersion = FirmwareVersion(major: 2, minor: 4, patch: 1)

    private var rssiDriftTask: Task<Void, Never>?

    init(name: String, rssi: Int) {
        self.name = name
        self.rssi = rssi
        startRSSIDrift()
    }

    var asHatchDevice: HatchDevice {
        HatchDevice(simulatorID: id, name: name, rssi: rssi)
    }

    var statePayload: DeviceStatePayload? {
        // Build an 8-byte payload matching DeviceStatePayload's init
        var bytes = [UInt8](repeating: 0, count: 8)
        bytes[0] = isPlaying ? 1 : 0
        bytes[1] = volume
        bytes[2] = brightness
        bytes[3] = red
        bytes[4] = green
        bytes[5] = blue
        bytes[6] = UInt8(timerLeft & 0xFF)
        bytes[7] = UInt8((timerLeft >> 8) & 0xFF)
        return DeviceStatePayload(data: Data(bytes))
    }

    // Simulate natural RSSI noise (+/- 3 dBm every 2s)
    private func startRSSIDrift() {
        rssiDriftTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 2_000_000_000)
                guard let self else { return }
                let drift = Int.random(in: -3...3)
                self.rssi = max(-95, min(-40, self.rssi + drift))
            }
        }
    }
}

// MARK: - HatchDevice simulator stub
//
// Creates a HatchDevice without a real CBPeripheral. The MockCBPeripheral
// is a no-op subclass — all methods are stubbed out. SimulatorEngine
// intercepts every command before it reaches the peripheral, so this is safe.

extension HatchDevice {
    init(simulatorID: UUID, name: String, rssi: Int) {
        self.id           = simulatorID
        self.peripheral   = MockCBPeripheral.shared
        self.name         = name
        self.rssi         = rssi
        self.discoveredAt = Date()
    }
}
