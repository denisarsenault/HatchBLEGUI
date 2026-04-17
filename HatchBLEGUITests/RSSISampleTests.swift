import XCTest
@testable import HatchBLEGUI

// MARK: - RSSISampleTests
//
// Tests the RSSI data model and the signal quality classification
// logic that drives the Charts color encoding.

final class RSSISampleTests: XCTestCase {

    // MARK: - RSSISample

    func test_rssiSample_hasUniqueID() {
        let a = RSSISample(timestamp: Date(), rssi: -60, deviceID: UUID())
        let b = RSSISample(timestamp: Date(), rssi: -60, deviceID: UUID())
        XCTAssertNotEqual(a.id, b.id)
    }

    func test_rssiSample_storesTimestamp() {
        let now = Date()
        let s   = RSSISample(timestamp: now, rssi: -55, deviceID: UUID())
        XCTAssertEqual(s.timestamp, now)
    }

    func test_rssiSample_storesRSSI() {
        let s = RSSISample(timestamp: Date(), rssi: -72, deviceID: UUID())
        XCTAssertEqual(s.rssi, -72)
    }

    func test_rssiSample_storesDeviceID() {
        let id = UUID()
        let s  = RSSISample(timestamp: Date(), rssi: -60, deviceID: id)
        XCTAssertEqual(s.deviceID, id)
    }

    // MARK: - Signal quality classification (mirrors HatchDevice.signalQuality)

    func test_signalQuality_excellent() {
        let d = HatchDevice(simulatorID: UUID(), name: "X", rssi: -45)
        XCTAssertEqual(d.signalQuality, "Excellent")
    }

    func test_signalQuality_good() {
        let d = HatchDevice(simulatorID: UUID(), name: "X", rssi: -60)
        XCTAssertEqual(d.signalQuality, "Good")
    }

    func test_signalQuality_fair() {
        let d = HatchDevice(simulatorID: UUID(), name: "X", rssi: -72)
        XCTAssertEqual(d.signalQuality, "Fair")
    }

    func test_signalQuality_poor() {
        let d = HatchDevice(simulatorID: UUID(), name: "X", rssi: -90)
        XCTAssertEqual(d.signalQuality, "Poor")
    }

    func test_signalQuality_boundaryExcellentToGood() {
        // Boundary at -50: ≥-50 is Excellent, -51 is Good
        XCTAssertEqual(HatchDevice(simulatorID: UUID(), name: "", rssi: -50).signalQuality, "Excellent")
        XCTAssertEqual(HatchDevice(simulatorID: UUID(), name: "", rssi: -51).signalQuality, "Good")
    }

    func test_signalQuality_boundaryGoodToFair() {
        XCTAssertEqual(HatchDevice(simulatorID: UUID(), name: "", rssi: -70).signalQuality, "Good")
        XCTAssertEqual(HatchDevice(simulatorID: UUID(), name: "", rssi: -71).signalQuality, "Fair")
    }

    // MARK: - RSSIIndicator bar count logic (mirrored from the view)

    func test_rssiBars_excellent() {
        XCTAssertEqual(barsFor(-45), 4)
    }

    func test_rssiBars_good() {
        XCTAssertEqual(barsFor(-55), 3)
    }

    func test_rssiBars_fair() {
        XCTAssertEqual(barsFor(-72), 2)
    }

    func test_rssiBars_poor() {
        XCTAssertEqual(barsFor(-90), 1)
    }

    /// Mirrors the bar calculation in RSSIIndicator view
    private func barsFor(_ rssi: Int) -> Int {
        switch rssi {
        case -50...0:       return 4
        case -65 ... -51:   return 3
        case -75 ... -66:   return 2
        default:            return 1
        }
    }

    // MARK: - HatchUUID uniqueness

    func test_hatchUUIDs_areAllDistinct() {
        let uuids = [
            HatchUUID.deviceService,
            HatchUUID.audioControl,
            HatchUUID.lightControl,
            HatchUUID.deviceState,
            HatchUUID.firmwareVersion,
            HatchUUID.otaControl,
            HatchUUID.otaData,
            HatchUUID.wifiProvisioning,
        ]
        XCTAssertEqual(uuids.count, Set(uuids).count, "Duplicate GATT UUIDs detected")
    }

    func test_hatchUUIDs_allServiceUUIDs_containsDeviceService() {
        XCTAssertTrue(HatchUUID.allServiceUUIDs.contains(HatchUUID.deviceService))
    }

    // MARK: - Command opcode uniqueness

    func test_audioCommandOpcodes_areDistinct() {
        let ops: [UInt8] = [
            AudioCommand.setVolume.rawValue,
            AudioCommand.setSound.rawValue,
            AudioCommand.play.rawValue,
            AudioCommand.stop.rawValue,
        ]
        XCTAssertEqual(ops.count, Set(ops).count)
    }

    func test_lightCommandOpcodes_areDistinct() {
        let ops: [UInt8] = [
            LightCommand.setRGB.rawValue,
            LightCommand.setBrightness.rawValue,
            LightCommand.off.rawValue,
        ]
        XCTAssertEqual(ops.count, Set(ops).count)
    }

    func test_audioAndLightOpcodes_dontCollide() {
        let audio: Set<UInt8> = [
            AudioCommand.setVolume.rawValue,
            AudioCommand.setSound.rawValue,
            AudioCommand.play.rawValue,
            AudioCommand.stop.rawValue,
        ]
        let light: Set<UInt8> = [
            LightCommand.setRGB.rawValue,
            LightCommand.setBrightness.rawValue,
            LightCommand.off.rawValue,
        ]
        XCTAssertTrue(audio.isDisjoint(with: light), "Audio and Light opcodes collide")
    }
}
