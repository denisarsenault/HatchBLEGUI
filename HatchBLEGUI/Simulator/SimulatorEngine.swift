import Foundation
import Combine

// MARK: - SimulatorEngine
//
// Drives all BLE-like activity without any hardware.
//
// Responsibilities:
//   • Populate discoveredDevices with fake HatchDevice entries
//   • Simulate the full connection handshake (scan → connect → services → chars → ready)
//     with realistic timing to exercise every ConnectionState case
//   • Drive periodic DeviceStatePayload notify events on the connected device
//   • Intercept commands (volume, light, play/stop, OTA, WiFi) and apply them to the
//     in-memory SimulatedDevice, then log them exactly as the real manager would
//   • Simulate OTA progress with chunked timing and CRC verification
//   • Simulate Wi-Fi provisioning handshake with a 3-second join delay
//   • Generate realistic RSSI drift and occasional reconnect events

@MainActor
final class SimulatorEngine: ObservableObject {

    static let shared = SimulatorEngine()
    private init() {}

    // MARK: - Published

    @Published private(set) var isSimulating: Bool = false
    @Published private(set) var devices: [SimulatedDevice] = []
    @Published private(set) var connectedDevice: SimulatedDevice?

    // Weak ref back to the manager we're driving
    weak var manager: HatchBLEManager?

    private let log = BLELogger.shared
    private var stateTickTask:   Task<Void, Never>?
    private var otaTask:         Task<Void, Never>?
    private var reconnectTimer:  Task<Void, Never>?
    private var discoveryTask:   Task<Void, Never>?

    // MARK: - Start / Stop

    func start(driving manager: HatchBLEManager) {
        guard !isSimulating else { return }
        self.manager   = manager
        isSimulating   = true

        log.info(.system, "── Simulator mode activated ──")
        log.info(.system, "No physical hardware required. All BLE events are synthetic.")

        devices = makeSimulatedDevices()
        log.info(.ble, "Simulator: injecting \(devices.count) virtual peripherals")

        // Push fake devices into manager's discoveredDevices with staggered timing
        startDiscoverySequence()
    }

    func stop() {
        stateTickTask?.cancel()
        otaTask?.cancel()
        reconnectTimer?.cancel()
        discoveryTask?.cancel()
        devices.removeAll()
        connectedDevice = nil
        isSimulating = false
        log.info(.system, "── Simulator mode deactivated ──")
    }

    // MARK: - Fake device inventory

    private func makeSimulatedDevices() -> [SimulatedDevice] {
        [
            SimulatedDevice(name: "Hatch Rest+ (Nursery)", rssi: -52),
            SimulatedDevice(name: "Hatch Baby (Master)",   rssi: -68),
            SimulatedDevice(name: "Hatch Restore 2",       rssi: -74),
        ]
    }

    // MARK: - Discovery sequence

    private func startDiscoverySequence() {
        guard let manager else { return }
        manager.connectionState = .scanning
        log.info(.ble, "Simulator: starting scan…")

        discoveryTask = Task {
            for (index, simDevice) in devices.enumerated() {
                // Stagger each device appearing 0.8s apart
                try? await Task.sleep(nanoseconds: UInt64(800_000_000 * (index + 1)))
                guard !Task.isCancelled else { return }
                let hd = simDevice.asHatchDevice
                if !manager.discoveredDevices.contains(where: { $0.id == hd.id }) {
                    manager.discoveredDevices.append(hd)
                    log.info(.ble, "Discovered: \(simDevice.name) [RSSI: \(simDevice.rssi) dBm, \(hd.signalQuality)]")
                }
            }
            log.info(.ble, "Simulator: scan complete — \(devices.count) device(s) found")
        }
    }

    // MARK: - Connection handshake simulation

    func simulateConnect(to simDevice: SimulatedDevice) {
        guard let manager else { return }
        log.info(.ble, "Initiating connection to \(simDevice.name)")

        Task {
            // connecting
            manager.connectionState = .connecting(MockCBPeripheral.shared)
            try? await Task.sleep(nanoseconds: 400_000_000)

            // MTU negotiation (logged by manager normally, we log manually here)
            let mtu = 512
            manager.negotiatedMTU = mtu
            log.info(.ble, "MTU negotiated: \(mtu) bytes (≈\(mtu) bytes/packet for OTA)")

            // discoverServices
            manager.connectionState = .discoveringServices(MockCBPeripheral.shared)
            log.debug(.ble, "Discovering services…")
            try? await Task.sleep(nanoseconds: 300_000_000)

            log.info(.ble, "Services discovered: \(HatchUUID.deviceService.uuidString.prefix(8))…")

            // discoverCharacteristics
            manager.connectionState = .discoveringCharacteristics(MockCBPeripheral.shared)
            let chars = ["audioControl", "lightControl", "deviceState[notify]",
                         "firmwareVersion", "otaControl", "otaData", "wifiProvisioning"]
            try? await Task.sleep(nanoseconds: 250_000_000)
            log.info(.ble, "Characteristics: \(chars.joined(separator: ", "))")
            log.debug(.ble, "Subscribed to deviceState notifications")
            log.debug(.ble, "Subscribed to otaControl notifications")

            // ready
            manager.connectionState = .ready(MockCBPeripheral.shared)
            manager.connectedDeviceName = simDevice.name
            connectedDevice = simDevice
            log.info(.ble, "✓ Device ready — MTU=\(mtu) bytes")

            // Start pushing state updates
            startStateTick(for: simDevice)

            // Randomly schedule an RSSI-based "weak signal" warning after 30s
            scheduleWeakSignalWarning(device: simDevice)
        }
    }

    func simulateDisconnect() {
        guard let manager else { return }
        stateTickTask?.cancel()
        stateTickTask = nil
        reconnectTimer?.cancel()
        reconnectTimer = nil
        connectedDevice = nil
        manager.connectionState = .disconnected
        manager.connectedDeviceName = nil
        log.info(.ble, "Disconnected cleanly (simulator)")
    }

    // MARK: - State notify tick

    private func startStateTick(for device: SimulatedDevice) {
        stateTickTask?.cancel()
        stateTickTask = Task {
            var tick = 0
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 1_000_000_000) // every 1 second
                guard !Task.isCancelled else { return }
                tick += 1

                // Decrement timer if running
                if device.timerLeft > 0 {
                    device.timerLeft -= 1
                    if device.timerLeft == 0 {
                        device.isPlaying = false
                        log.info(.ble, "Timer expired — device stopped playback")
                    }
                }

                // Push state update to manager
                if let payload = device.statePayload {
                    manager?.deviceState = payload
                }

                // Record RSSI sample for Charts and update sidebar
                ConnectionHistoryManager.shared.recordRSSI(device.rssi, deviceID: device.id)
                if let idx = manager?.discoveredDevices.firstIndex(where: { $0.id == device.id }) {
                    manager?.discoveredDevices[idx].rssi = device.rssi
                }

                // Heartbeat every 10s at DEBUG level
                if tick % 10 == 0 {
                    log.debug(.ble, "State tick #\(tick) — vol:\(device.volume) bri:\(device.brightness) playing:\(device.isPlaying)")
                }
            }
        }
    }

    // MARK: - Command handlers (called by SimulatorBLEManager overrides)

    func handleSetVolume(_ volume: Int) {
        guard let d = connectedDevice else { return }
        let v = UInt8(max(0, min(100, volume)))
        d.volume = v
        log.debug(.ble, "Set volume → \(v)")
    }

    func handleSetLight(red: UInt8, green: UInt8, blue: UInt8) {
        guard let d = connectedDevice else { return }
        d.red = red; d.green = green; d.blue = blue
        log.debug(.ble, "Set light → RGB(\(red),\(green),\(blue))")
    }

    func handleSetBrightness(_ brightness: Int) {
        guard let d = connectedDevice else { return }
        let b = UInt8(max(0, min(100, brightness)))
        d.brightness = b
        log.debug(.ble, "Set brightness → \(b)")
    }

    func handlePlay() {
        guard let d = connectedDevice else { return }
        d.isPlaying = true
        log.info(.ble, "Command: PLAY")
        log.debug(.queue, "Write ACK received")
    }

    func handleStop() {
        guard let d = connectedDevice else { return }
        d.isPlaying = false
        log.info(.ble, "Command: STOP")
        log.debug(.queue, "Write ACK received")
    }

    func handleReadFirmware() async -> FirmwareVersion {
        log.info(.ble, "Reading firmware version…")
        try? await Task.sleep(nanoseconds: 200_000_000)
        let v = connectedDevice?.firmwareVersion ?? FirmwareVersion(major: 2, minor: 4, patch: 1)
        log.info(.ble, "Firmware version: v\(v)")
        return v
    }

    // MARK: - OTA simulation

    func handleOTA(firmwareSize: Int) async {
        guard let manager else { return }
        let mtu = manager.negotiatedMTU
        let totalPackets = (firmwareSize + mtu - 1) / mtu
        log.info(.ota, "Starting OTA — \(firmwareSize) bytes, MTU=\(mtu), \(totalPackets) packets")

        // Query offset
        log.debug(.ble, "Simulator: OTA control notify: 0500000000")
        try? await Task.sleep(nanoseconds: 150_000_000)
        log.info(.ota, "Resume offset: 0 / \(firmwareSize)")

        // Begin
        log.info(.ota, "Device ready — starting data transfer")
        try? await Task.sleep(nanoseconds: 200_000_000)

        // Transfer — update progress in chunks
        let steps = 40
        for i in 1...steps {
            guard !Task.isCancelled else { return }
            try? await Task.sleep(nanoseconds: 80_000_000) // 80ms per step
            let progress = Double(i) / Double(steps)
            manager.otaProgress = progress
            let bytesDone = Int(progress * Double(firmwareSize))
            if i % 5 == 0 {
                log.debug(.ota, "Transfer progress: \(Int(progress * 100))% (\(bytesDone)/\(firmwareSize) bytes)")
            }
        }

        log.info(.ota, "Data transfer complete — sending CRC32")
        try? await Task.sleep(nanoseconds: 300_000_000)

        // Simulate successful checksum
        log.debug(.ble, "Simulator: OTA control notify: 03")
        log.info(.ota, "Checksum verified — device rebooting")
        manager.otaProgress = 1.0

        // Simulate reboot reconnect
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        log.info(.ble, "Device came back online after firmware update")
        if let d = connectedDevice { startStateTick(for: d) }
    }

    // MARK: - Wi-Fi provisioning simulation

    func handleProvisioning(ssid: String, password: String) async {
        log.info(.wifi, "Starting BLE-assisted provisioning for SSID: \(ssid)")
        let payload = Data.wifiCredentials(ssid: ssid, password: password)
        log.debug(.wifi, "TLV payload: \(payload.map { String(format: "%02X", $0) }.joined(separator: " "))")
        try? await Task.sleep(nanoseconds: 300_000_000)
        log.debug(.wifi, "Credentials write ACKed")
        log.info(.wifi, "Credentials written — device joining \(ssid)")
        try? await Task.sleep(nanoseconds: 2_500_000_000)
        log.info(.wifi, "Device connected to \(ssid) at 192.168.1.42")
    }

    // MARK: - Misc simulated events

    private func scheduleWeakSignalWarning(device: SimulatedDevice) {
        Task {
            // After 45s of connection, simulate a momentary weak signal
            try? await Task.sleep(nanoseconds: 45_000_000_000)
            guard connectedDevice?.id == device.id else { return }
            log.warn(.ble, "RSSI dropped to -88 dBm — signal weak, reconnect risk elevated")
            try? await Task.sleep(nanoseconds: 5_000_000_000)
            log.info(.ble, "Signal recovered: RSSI -61 dBm")
        }
    }

    // MARK: - Simulate random reconnect scenario (triggered from UI)

    func simulateDropAndReconnect() {
        guard let manager, let device = connectedDevice else { return }
        stateTickTask?.cancel()
        log.warn(.ble, "Simulating connection drop…")
        manager.connectionState = .error(.connectionFailed(nil))

        reconnectTimer = Task {
            for attempt in 1...3 {
                let delay = min(30.0, pow(2.0, Double(attempt - 1)))
                log.warn(.ble, "Scheduling reconnect attempt \(attempt) in \(Int(delay))s")
                try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
                guard !Task.isCancelled else { return }
                if attempt == 2 {
                    // Succeed on attempt 2
                    log.info(.ble, "Connected to \(device.name)")
                    manager.negotiatedMTU = 512
                    log.info(.ble, "MTU negotiated: 512 bytes")
                    manager.connectionState = .ready(MockCBPeripheral.shared)
                    manager.connectedDeviceName = device.name
                    log.info(.ble, "✓ Device ready — MTU=512 bytes (reconnected)")
                    startStateTick(for: device)
                    return
                }
            }
        }
    }
}
