import CoreBluetooth
import Combine
import Foundation

@MainActor
class HatchBLEManager: NSObject, ObservableObject {

    // MARK: - Published

    @Published var connectionState    : ConnectionState = .disconnected
    @Published var discoveredDevices  : [HatchDevice]   = []
    @Published var deviceState        : DeviceStatePayload?
    @Published var negotiatedMTU      : Int             = 20
    @Published var otaProgress        : Double          = 0.0
    @Published var connectedDeviceName: String?

    // MARK: - Subsystems

    let commandQueue         = BLECommandQueue()
    private let otaManager   = OTAUpdateManager()
    private let wifiManager  = WifiProvisioningManager()
    private let log          = BLELogger.shared
    let history              = ConnectionHistoryManager.shared

    // MARK: - CoreBluetooth

    private var central: CBCentralManager!

    private var audioChar:       CBCharacteristic?
    private var lightChar:       CBCharacteristic?
    private var deviceStateChar: CBCharacteristic?
    private var firmwareChar:    CBCharacteristic?
    private var otaControlChar:  CBCharacteristic?
    private var otaDataChar:     CBCharacteristic?
    private var wifiChar:        CBCharacteristic?

    // MARK: - Reconnection

    private var reconnectAttempts  = 0
    private var reconnectTask      : Task<Void, Never>?
    private var targetPeripheralID : UUID?

    // MARK: - Init

    override init() {
        super.init()
        otaManager.manager  = self
        wifiManager.manager = self
        // macOS: no restore identifier needed (app is never suspended like on iOS)
        central = CBCentralManager(delegate: self, queue: .main,
                                   options: [CBCentralManagerOptionShowPowerAlertKey: true])
        log.info(.system, "HatchBLEManager initialised")
    }

    // MARK: - Scanning

    func startScanning() {
        guard central.state == .poweredOn else {
            log.error(.ble, "Cannot scan — Bluetooth state: \(central.state.rawValue)")
            connectionState = .error(.bluetoothUnavailable(central.state))
            return
        }
        discoveredDevices.removeAll()
        connectionState = .scanning
        central.scanForPeripherals(withServices: HatchUUID.allServiceUUIDs,
                                   options: [CBCentralManagerScanOptionAllowDuplicatesKey: false])
        log.info(.ble, "Scanning for Hatch devices (service UUID: \(HatchUUID.deviceService.uuidString.prefix(8))…)")
    }

    func stopScanning() {
        central.stopScan()
        if case .scanning = connectionState { connectionState = .disconnected }
        log.info(.ble, "Scan stopped — \(discoveredDevices.count) device(s) found")
    }

    func connect(to device: HatchDevice) {
        stopScanning()
        targetPeripheralID = device.id
        reconnectAttempts  = 0
        log.info(.ble, "Initiating connection to \(device.name) [\(device.id.uuidString.prefix(8))]")
        performConnect(peripheral: device.peripheral)
    }

    func disconnect() {
        reconnectTask?.cancel(); reconnectTask = nil
        targetPeripheralID = nil; reconnectAttempts = 0
        if let p = connectionState.peripheral {
            log.info(.ble, "Disconnecting from \(p.name ?? "device")")
            central.cancelPeripheralConnection(p)
        }
        connectionState = .disconnected
        connectedDeviceName = nil
        clearCharacteristics()
    }

    // MARK: - Commands

    func setVolume(_ volume: Int) async throws {
        try requireReady()
        let v = UInt8(max(0, min(100, volume)))
        log.debug(.ble, "Set volume → \(v)")
        try await write(data: .hatchCommand(opcode: AudioCommand.setVolume.rawValue, payload: [v]),
                        to: audioChar!, type: .withoutResponse)
    }

    func setLight(red: UInt8, green: UInt8, blue: UInt8) async throws {
        try requireReady()
        log.debug(.ble, "Set light → RGB(\(red),\(green),\(blue))")
        try await write(data: .hatchCommand(opcode: LightCommand.setRGB.rawValue, payload: [red, green, blue]),
                        to: lightChar!, type: .withoutResponse)
    }

    func setBrightness(_ brightness: Int) async throws {
        try requireReady()
        let b = UInt8(max(0, min(100, brightness)))
        log.debug(.ble, "Set brightness → \(b)")
        try await write(data: .hatchCommand(opcode: LightCommand.setBrightness.rawValue, payload: [b]),
                        to: lightChar!, type: .withoutResponse)
    }

    func play() async throws {
        try requireReady()
        log.info(.ble, "Command: PLAY")
        try await write(data: .hatchCommand(opcode: AudioCommand.play.rawValue), to: audioChar!, type: .withResponse)
    }

    func stop() async throws {
        try requireReady()
        log.info(.ble, "Command: STOP")
        try await write(data: .hatchCommand(opcode: AudioCommand.stop.rawValue), to: audioChar!, type: .withResponse)
    }

    func readFirmwareVersion() async throws -> FirmwareVersion {
        guard case .ready(let p) = connectionState, let char = firmwareChar else { throw BLEError.notReady }
        log.info(.ble, "Reading firmware version…")
        return try await withCheckedThrowingContinuation { cont in
            pendingReadContinuation = cont
            p.readValue(for: char)
            armReadTimeout()
        }
    }

    func startOTAUpdate(firmware: Data) async throws {
        try requireReady()
        guard let cc = otaControlChar, let dc = otaDataChar else { throw BLEError.notReady }
        guard case .ready(let p) = connectionState else { throw BLEError.notReady }
        try await otaManager.performUpdate(firmware: firmware, peripheral: p,
                                           controlChar: cc, dataChar: dc, mtu: negotiatedMTU)
    }

    func provisionWifi(ssid: String, password: String) async throws {
        try requireReady()
        guard let char = wifiChar else { throw BLEError.notReady }
        guard case .ready(let p) = connectionState else { throw BLEError.notReady }
        try await wifiManager.provision(ssid: ssid, password: password, peripheral: p, characteristic: char)
    }

    // MARK: - Internal write routing

    func write(data: Data, to characteristic: CBCharacteristic,
               type: CBCharacteristicWriteType = .withResponse) async throws {
        guard case .ready(let p) = connectionState else { throw BLEError.notReady }
        if type == .withoutResponse {
            p.writeValue(data, for: characteristic, type: .withoutResponse)
            return
        }
        try await commandQueue.enqueue(characteristic: characteristic, data: data,
                                       writeType: .withResponse, peripheral: p)
    }

    // MARK: - Helpers

    private func requireReady() throws {
        guard case .ready = connectionState else { throw BLEError.notReady }
    }

    private func performConnect(peripheral: CBPeripheral) {
        connectionState = .connecting(peripheral)
        central.connect(peripheral, options: nil)
    }

    private func scheduleReconnect(peripheral: CBPeripheral) {
        reconnectTask?.cancel()
        reconnectAttempts += 1
        let delay = min(30.0, pow(2.0, Double(reconnectAttempts - 1)))
        log.warn(.ble, "Scheduling reconnect attempt \(reconnectAttempts) in \(String(format: "%.0f", delay))s")
        reconnectTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
            guard !Task.isCancelled else { return }
            if let self {
                await self.performConnect(peripheral: peripheral)
            }
        }
    }

    private func clearCharacteristics() {
        audioChar = nil; lightChar = nil; deviceStateChar = nil
        firmwareChar = nil; otaControlChar = nil; otaDataChar = nil; wifiChar = nil
    }

    private func negotiateMTU(with peripheral: CBPeripheral) {
        let mtu = peripheral.maximumWriteValueLength(for: .withoutResponse)
        negotiatedMTU = mtu
        log.info(.ble, "MTU negotiated: \(mtu) bytes (≈\(mtu) bytes/packet for OTA)")
    }

    // MARK: - RSSI Polling (every 3s while connected)

    private var rssiPollTask: Task<Void, Never>?

    private func startRSSIPoll(peripheral: CBPeripheral) {
        stopRSSIPoll()
        rssiPollTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 3_000_000_000)
                guard !Task.isCancelled else { return }
                peripheral.readRSSI()
            }
        }
    }

    private func stopRSSIPoll() {
        rssiPollTask?.cancel()
        rssiPollTask = nil
    }

    // One-shot async read support
    private var pendingReadContinuation: CheckedContinuation<FirmwareVersion, Error>?
    private var readTimeoutTask: Task<Void, Never>?

    private func armReadTimeout() {
        readTimeoutTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 5_000_000_000)
            guard !Task.isCancelled else { return }
            if let self {
                await self.fulfillRead(error: BLEError.readTimeout)
            }
        }
    }

    func fulfillRead(data: Data? = nil, error: Error? = nil) {
        readTimeoutTask?.cancel(); readTimeoutTask = nil
        guard let cont = pendingReadContinuation else { return }
        pendingReadContinuation = nil
        if let error { cont.resume(throwing: error) }
        else if let data, let v = FirmwareVersion(data: data) { cont.resume(returning: v) }
        else { cont.resume(throwing: BLEError.readTimeout) }
    }
}

// MARK: - CBCentralManagerDelegate

@MainActor extension HatchBLEManager: CBCentralManagerDelegate {

    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        let stateNames = ["unknown","resetting","unsupported","unauthorized","poweredOff","poweredOn"]
        let name = central.state.rawValue < stateNames.count ? stateNames[central.state.rawValue] : "\(central.state.rawValue)"
        log.info(.ble, "Central state changed → \(name)")
        if central.state != .poweredOn {
            connectionState = .error(.bluetoothUnavailable(central.state))
        }
    }

    func centralManager(_ central: CBCentralManager, didDiscover peripheral: CBPeripheral,
                        advertisementData: [String: Any], rssi RSSI: NSNumber) {
        var device = HatchDevice(peripheral: peripheral, rssi: RSSI.intValue)
        if let localName = advertisementData[CBAdvertisementDataLocalNameKey] as? String {
            device.name = localName
        }
        if !discoveredDevices.contains(where: { $0.id == device.id }) {
            discoveredDevices.append(device)
            log.info(.ble, "Discovered: \(device.name) [RSSI: \(RSSI) dBm, \(device.signalQuality)]")
        }
    }

    func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        log.info(.ble, "Connected to \(peripheral.name ?? peripheral.identifier.uuidString)")
        reconnectAttempts = 0
        peripheral.delegate = self
        negotiateMTU(with: peripheral)
        connectedDeviceName = peripheral.name
        connectionState = .discoveringServices(peripheral)
        log.debug(.ble, "Discovering services…")
        peripheral.discoverServices(HatchUUID.allServiceUUIDs)

        // Record history
        if let device = discoveredDevices.first(where: { $0.id == peripheral.identifier }) {
            let kind: ConnectionEvent.Kind = reconnectAttempts > 0 ? .reconnected : .connected
            history.record(kind, device: device)
        }
        startRSSIPoll(peripheral: peripheral)
    }

    func centralManager(_ central: CBCentralManager, didFailToConnect peripheral: CBPeripheral, error: Error?) {
        log.error(.ble, "Failed to connect: \(error?.localizedDescription ?? "unknown error")")
        connectionState = .error(.connectionFailed(error))
        scheduleReconnect(peripheral: peripheral)
    }

    func centralManager(_ central: CBCentralManager, didDisconnectPeripheral peripheral: CBPeripheral, error: Error?) {
        commandQueue.flush()
        clearCharacteristics()
        connectedDeviceName = nil
        stopRSSIPoll()

        let device = discoveredDevices.first { $0.id == peripheral.identifier }

        if let error {
            log.warn(.ble, "Disconnected with error: \(error.localizedDescription)")
            connectionState = .error(.connectionFailed(error))
            if let d = device { history.record(.dropped, device: d, detail: error.localizedDescription) }
            if targetPeripheralID != nil { scheduleReconnect(peripheral: peripheral) }
        } else {
            log.info(.ble, "Disconnected cleanly from \(peripheral.name ?? "device")")
            connectionState = .disconnected
            if let d = device { history.record(.disconnected, device: d) }
        }
    }
}

// MARK: - CBPeripheralDelegate

@MainActor extension HatchBLEManager: CBPeripheralDelegate {

    func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        if let error {
            log.error(.ble, "Service discovery failed: \(error.localizedDescription)")
            connectionState = .error(.serviceDiscoveryFailed(error)); return
        }
        let serviceUUIDs = (peripheral.services ?? []).map { $0.uuid.uuidString.prefix(8) }.joined(separator: ", ")
        log.info(.ble, "Services discovered: \(serviceUUIDs)…")
        connectionState = .discoveringCharacteristics(peripheral)
        for service in peripheral.services ?? [] {
            peripheral.discoverCharacteristics(nil, for: service)
        }
    }

    func peripheral(_ peripheral: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: Error?) {
        if let error {
            log.error(.ble, "Characteristic discovery failed: \(error.localizedDescription)")
            connectionState = .error(.characteristicDiscoveryFailed(error)); return
        }
        var discovered: [String] = []
        for char in service.characteristics ?? [] {
            switch char.uuid {
            case HatchUUID.audioControl:    audioChar       = char; discovered.append("audioControl")
            case HatchUUID.lightControl:    lightChar       = char; discovered.append("lightControl")
            case HatchUUID.deviceState:     deviceStateChar = char; discovered.append("deviceState[notify]")
            case HatchUUID.firmwareVersion: firmwareChar    = char; discovered.append("firmwareVersion")
            case HatchUUID.otaControl:      otaControlChar  = char; discovered.append("otaControl")
            case HatchUUID.otaData:         otaDataChar     = char; discovered.append("otaData")
            case HatchUUID.wifiProvisioning:wifiChar        = char; discovered.append("wifiProvisioning")
            default: break
            }
        }
        log.info(.ble, "Characteristics: \(discovered.joined(separator: ", "))")
        if let sc = deviceStateChar, sc.properties.contains(.notify) {
            peripheral.setNotifyValue(true, for: sc)
            log.debug(.ble, "Subscribed to deviceState notifications")
        }
        if let oc = otaControlChar, oc.properties.contains(.notify) {
            peripheral.setNotifyValue(true, for: oc)
            log.debug(.ble, "Subscribed to otaControl notifications")
        }
        connectionState = .ready(peripheral)
        log.info(.ble, "✓ Device ready — MTU=\(negotiatedMTU) bytes")
    }

    func peripheral(_ peripheral: CBPeripheral, didUpdateValueFor characteristic: CBCharacteristic, error: Error?) {
        if let error { log.error(.ble, "Value update error: \(error.localizedDescription)"); return }
        guard let data = characteristic.value else { return }
        switch characteristic.uuid {
        case HatchUUID.deviceState:
            if let state = DeviceStatePayload(data: data) {
                deviceState = state
                log.debug(.ble, "State notify — playing:\(state.isPlaying) vol:\(state.volume) bri:\(state.brightness)")
            }
        case HatchUUID.firmwareVersion:
            if let v = FirmwareVersion(data: data) { log.info(.ble, "Firmware version: v\(v)") }
            fulfillRead(data: data)
        case HatchUUID.otaControl:
            log.debug(.ota, "OTA control notify: \(data.map { String(format: "%02X", $0) }.joined())")
            otaManager.didReceiveControlNotification(data: data)
        default: break
        }
    }

    func peripheral(_ peripheral: CBPeripheral, didWriteValueFor characteristic: CBCharacteristic, error: Error?) {
        if let error { log.warn(.ble, "Write error on \(characteristic.uuid.uuidString.prefix(8))…: \(error.localizedDescription)") }
        commandQueue.didReceiveWriteAck(error: error)
        if characteristic.uuid == HatchUUID.otaData || characteristic.uuid == HatchUUID.otaControl {
            otaManager.didReceiveWriteAck(error: error)
        }
        if characteristic.uuid == HatchUUID.wifiProvisioning {
            wifiManager.didReceiveWriteAck(error: error)
        }
    }

    func peripheral(_ peripheral: CBPeripheral, didUpdateNotificationStateFor characteristic: CBCharacteristic, error: Error?) {
        if let error { log.warn(.ble, "Notification subscribe error: \(error.localizedDescription)"); return }
        log.debug(.ble, "Notifications \(characteristic.isNotifying ? "enabled" : "disabled") for \(characteristic.uuid.uuidString.prefix(8))…")
    }

    func peripheral(_ peripheral: CBPeripheral, didReadRSSI RSSI: NSNumber, error: Error?) {
        guard error == nil else { return }
        let rssi = RSSI.intValue
        log.debug(.ble, "RSSI polled: \(rssi) dBm")
        history.recordRSSI(rssi, deviceID: peripheral.identifier)
        // Keep displayed RSSI current in the sidebar
        if let idx = discoveredDevices.firstIndex(where: { $0.id == peripheral.identifier }) {
            discoveredDevices[idx].rssi = rssi
        }
    }
}
