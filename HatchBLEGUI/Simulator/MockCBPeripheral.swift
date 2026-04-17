import CoreBluetooth
import Foundation

// MARK: - MockCBPeripheral
//
// CBPeripheral cannot be instantiated directly — it's always vended by
// CBCentralManager. For simulator mode we need a stand-in that we can
// store in HatchDevice without triggering any real BLE operations.
//
// This class is ONLY used as a type-safe placeholder. Every code path that
// would call peripheral.writeValue / peripheral.readValue / etc. is
// guarded by `SimulatorEngine.isSimulating` and short-circuited before
// reaching the peripheral. The mock object itself does nothing.

final class MockCBPeripheral: CBPeripheral {

    static let shared: MockCBPeripheral = {
        // Allocate via Obj-C runtime to bypass CBPeripheral's private initialiser
        let p = MockCBPeripheral.perform(NSSelectorFromString("alloc"))!
                                .takeUnretainedValue() as! MockCBPeripheral
        return p
    }()

    // Override identifier so stub devices have a stable UUID
    override var identifier: UUID { UUID(uuidString: "00000000-0000-0000-0000-000000000000")! }
    override var name: String?    { "Mock" }
    override var state: CBPeripheralState { .disconnected }

    // No-op all write/read/discover methods — sim mode never reaches these
    override func discoverServices(_ serviceUUIDs: [CBUUID]?)           {}
    override func discoverCharacteristics(_ c: [CBUUID]?, for s: CBService) {}
    override func writeValue(_ data: Data, for c: CBCharacteristic, type: CBCharacteristicWriteType) {}
    override func readValue(for c: CBCharacteristic)                    {}
    override func setNotifyValue(_ enabled: Bool, for c: CBCharacteristic) {}
    override func readRSSI()                                            {}
}
