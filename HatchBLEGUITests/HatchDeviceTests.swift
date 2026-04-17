import XCTest
@testable import HatchBLEGUI

// MARK: - HatchDeviceTests

final class HatchDeviceTests: XCTestCase {

    // MARK: - FirmwareVersion parsing

    func test_firmwareVersion_parsesThreeBytes() {
        let data = Data([2, 4, 1])
        let v = FirmwareVersion(data: data)
        XCTAssertNotNil(v)
        XCTAssertEqual(v?.major, 2)
        XCTAssertEqual(v?.minor, 4)
        XCTAssertEqual(v?.patch, 1)
    }

    func test_firmwareVersion_parsesExtraBytes() {
        // Should succeed even with trailing bytes
        let data = Data([1, 0, 3, 99, 100])
        XCTAssertNotNil(FirmwareVersion(data: data))
    }

    func test_firmwareVersion_failsOnShortData() {
        XCTAssertNil(FirmwareVersion(data: Data([1, 0])))
        XCTAssertNil(FirmwareVersion(data: Data()))
    }

    func test_firmwareVersion_description() {
        let v = FirmwareVersion(major: 2, minor: 4, patch: 1)
        XCTAssertEqual(v.description, "2.4.1")
    }

    func test_firmwareVersion_comparable() {
        let v1 = FirmwareVersion(major: 2, minor: 3, patch: 0)
        let v2 = FirmwareVersion(major: 2, minor: 4, patch: 1)
        let v3 = FirmwareVersion(major: 3, minor: 0, patch: 0)
        XCTAssertLessThan(v1, v2)
        XCTAssertLessThan(v2, v3)
        XCTAssertLessThan(v1, v3)
        XCTAssertEqual(v2, FirmwareVersion(major: 2, minor: 4, patch: 1))
    }

    func test_firmwareVersion_patchDifference() {
        let v1 = FirmwareVersion(major: 1, minor: 0, patch: 0)
        let v2 = FirmwareVersion(major: 1, minor: 0, patch: 5)
        XCTAssertLessThan(v1, v2)
    }

    // MARK: - DeviceStatePayload parsing

    func test_deviceStatePayload_parsesCorrectly() {
        let bytes: [UInt8] = [
            1,    // isPlaying = true
            75,   // volume = 75
            90,   // brightness = 90
            255,  // red
            100,  // green
            50,   // blue
            0x3C, // timerRemaining low byte  = 60s
            0x00  // timerRemaining high byte
        ]
        let payload = DeviceStatePayload(data: Data(bytes))
        XCTAssertNotNil(payload)
        XCTAssertTrue(payload!.isPlaying)
        XCTAssertEqual(payload!.volume, 75)
        XCTAssertEqual(payload!.brightness, 90)
        XCTAssertEqual(payload!.red, 255)
        XCTAssertEqual(payload!.green, 100)
        XCTAssertEqual(payload!.blue, 50)
        XCTAssertEqual(payload!.timerRemaining, 60)
    }

    func test_deviceStatePayload_notPlayingWhenByteIsZero() {
        var bytes = [UInt8](repeating: 0, count: 8)
        bytes[0] = 0
        let payload = DeviceStatePayload(data: Data(bytes))
        XCTAssertEqual(payload?.isPlaying, false)
    }

    func test_deviceStatePayload_failsOnShortData() {
        XCTAssertNil(DeviceStatePayload(data: Data([1, 2, 3])))
    }

    func test_deviceStatePayload_timerRemainingLittleEndian() {
        // 300 seconds = 0x012C → low byte 0x2C, high byte 0x01
        var bytes = [UInt8](repeating: 0, count: 8)
        bytes[6] = 0x2C
        bytes[7] = 0x01
        let payload = DeviceStatePayload(data: Data(bytes))
        XCTAssertEqual(payload?.timerRemaining, 300)
    }

    // MARK: - Data command helpers

    func test_hatchCommand_opcodeOnly() {
        let data = Data.hatchCommand(opcode: 0x03)
        XCTAssertEqual(data.count, 1)
        XCTAssertEqual(data[0], 0x03)
    }

    func test_hatchCommand_withPayload() {
        let data = Data.hatchCommand(opcode: 0x01, payload: [75])
        XCTAssertEqual(data.count, 2)
        XCTAssertEqual(data[0], 0x01)  // AudioCommand.setVolume
        XCTAssertEqual(data[1], 75)
    }

    func test_hatchCommand_multiBytePayload() {
        let data = Data.hatchCommand(opcode: 0x10, payload: [255, 140, 0])
        XCTAssertEqual(data.count, 4)
        XCTAssertEqual(data[1], 255)
        XCTAssertEqual(data[2], 140)
        XCTAssertEqual(data[3], 0)
    }

    func test_wifiCredentials_startsWith30Opcode() {
        let data = Data.wifiCredentials(ssid: "MyNetwork", password: "password123")
        XCTAssertEqual(data[0], WifiCommand.sendCredentials.rawValue)
    }

    func test_wifiCredentials_containsSSID() {
        let ssid = "TestNetwork"
        let data = Data.wifiCredentials(ssid: ssid, password: "secret")
        let str  = String(data: data, encoding: .utf8)
        // SSID bytes should appear in TLV payload
        let ssidData = ssid.data(using: .utf8)!
        XCTAssertTrue(data.range(of: ssidData) != nil)
    }

    func test_wifiCredentials_tlvStructure() {
        // Verify TLV: [0x30][0x01][ssidLen][ssidBytes][0x02][passLen][passBytes]
        let data = Data.wifiCredentials(ssid: "AB", password: "CD")
        // Byte 0: command opcode (0x30)
        XCTAssertEqual(data[0], 0x30)
        // Byte 1: tag 0x01 (SSID)
        XCTAssertEqual(data[1], 0x01)
        // Byte 2: SSID length = 2
        XCTAssertEqual(data[2], 2)
        // Bytes 3-4: "AB"
        XCTAssertEqual(data[3], UInt8(ascii: "A"))
        XCTAssertEqual(data[4], UInt8(ascii: "B"))
        // Byte 5: tag 0x02 (Password)
        XCTAssertEqual(data[5], 0x02)
    }

    // MARK: - HatchDevice simulator stub

    func test_simulatorStub_createsValidDevice() {
        let id     = UUID()
        let device = HatchDevice(simulatorID: id, name: "Test Device", rssi: -60)
        XCTAssertEqual(device.id, id)
        XCTAssertEqual(device.name, "Test Device")
        XCTAssertEqual(device.rssi, -60)
    }

    func test_simulatorStub_signalQuality() {
        XCTAssertEqual(HatchDevice(simulatorID: UUID(), name: "", rssi: -45).signalQuality, "Excellent")
        XCTAssertEqual(HatchDevice(simulatorID: UUID(), name: "", rssi: -60).signalQuality, "Good")
        XCTAssertEqual(HatchDevice(simulatorID: UUID(), name: "", rssi: -72).signalQuality, "Fair")
        XCTAssertEqual(HatchDevice(simulatorID: UUID(), name: "", rssi: -90).signalQuality, "Poor")
    }
}
