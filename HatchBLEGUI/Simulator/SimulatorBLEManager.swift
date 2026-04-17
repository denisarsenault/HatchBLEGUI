import CoreBluetooth
import Foundation

// MARK: - SimulatorBLEManager
//
// Subclass of HatchBLEManager that overrides every command method to
// route through SimulatorEngine when simulation is active.
// When simulation is OFF, all super calls fall through to the real
// CoreBluetooth implementation — the app is fully functional either way.

@MainActor
final class SimulatorBLEManager: HatchBLEManager {

    let simulator = SimulatorEngine.shared

    override init() {
        super.init()
        simulator.manager = self
    }

    // MARK: - Scanning overrides

    override func startScanning() {
        if simulator.isSimulating {
            BLELogger.shared.info(.system, "Simulator: startScanning() intercepted")
            simulator.start(driving: self)
        } else {
            super.startScanning()
        }
    }

    override func stopScanning() {
        if simulator.isSimulating {
            if case .scanning = connectionState { connectionState = .disconnected }
            BLELogger.shared.info(.ble, "Scan stopped (simulator) — \(discoveredDevices.count) device(s)")
        } else {
            super.stopScanning()
        }
    }

    override func connect(to device: HatchDevice) {
        guard simulator.isSimulating else { super.connect(to: device); return }
        guard let simDevice = simulator.devices.first(where: { $0.id == device.id }) else {
            super.connect(to: device); return
        }
        simulator.simulateConnect(to: simDevice)
    }

    override func disconnect() {
        if simulator.isSimulating {
            simulator.simulateDisconnect()
        } else {
            super.disconnect()
        }
    }

    // MARK: - Command overrides

    override func setVolume(_ volume: Int) async throws {
        guard simulator.isSimulating && simulator.connectedDevice != nil else {
            try await super.setVolume(volume); return
        }
        simulator.handleSetVolume(volume)
    }

    override func setLight(red: UInt8, green: UInt8, blue: UInt8) async throws {
        guard simulator.isSimulating && simulator.connectedDevice != nil else {
            try await super.setLight(red: red, green: green, blue: blue); return
        }
        simulator.handleSetLight(red: red, green: green, blue: blue)
    }

    override func setBrightness(_ brightness: Int) async throws {
        guard simulator.isSimulating && simulator.connectedDevice != nil else {
            try await super.setBrightness(brightness); return
        }
        simulator.handleSetBrightness(brightness)
    }

    override func play() async throws {
        guard simulator.isSimulating && simulator.connectedDevice != nil else {
            try await super.play(); return
        }
        simulator.handlePlay()
    }

    override func stop() async throws {
        guard simulator.isSimulating && simulator.connectedDevice != nil else {
            try await super.stop(); return
        }
        simulator.handleStop()
    }

    override func readFirmwareVersion() async throws -> FirmwareVersion {
        guard simulator.isSimulating && simulator.connectedDevice != nil else {
            return try await super.readFirmwareVersion()
        }
        return await simulator.handleReadFirmware()
    }

    override func startOTAUpdate(firmware: Data) async throws {
        guard simulator.isSimulating && simulator.connectedDevice != nil else {
            try await super.startOTAUpdate(firmware: firmware); return
        }
        await simulator.handleOTA(firmwareSize: firmware.count)
    }

    override func provisionWifi(ssid: String, password: String) async throws {
        guard simulator.isSimulating && simulator.connectedDevice != nil else {
            try await super.provisionWifi(ssid: ssid, password: password); return
        }
        await simulator.handleProvisioning(ssid: ssid, password: password)
    }

    // MARK: - Simulator control (called from SimulatorControlView)

    func toggleSimulator() {
        if simulator.isSimulating {
            simulator.stop()
            // Reset to real BLE state
            connectionState = .disconnected
            discoveredDevices.removeAll()
            connectedDeviceName = nil
            deviceState = nil
            otaProgress = 0
        } else {
            simulator.start(driving: self)
        }
    }

    func simulateDropAndReconnect() {
        guard simulator.isSimulating else { return }
        simulator.simulateDropAndReconnect()
    }
}
