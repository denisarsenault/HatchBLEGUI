import XCTest
@testable import HatchBLEGUI

// MARK: - ConnectionHistoryTests

@MainActor
final class ConnectionHistoryTests: XCTestCase {

    private var history: ConnectionHistoryManager!
    private let deviceID   = UUID()
    private let deviceName = "Test Hatch Device"

    private var fakeDevice: HatchDevice {
        HatchDevice(simulatorID: deviceID, name: deviceName, rssi: -60)
    }

    override func setUp() async throws {
        try await super.setUp()
        history = ConnectionHistoryManager.shared
        history.clearHistory()
    }

    // MARK: - Event recording

    func test_record_appendsEvent() {
        history.record(.connected, device: fakeDevice)
        XCTAssertEqual(history.events(for: deviceID).count, 1)
    }

    func test_record_capturesDeviceName() {
        history.record(.connected, device: fakeDevice)
        XCTAssertEqual(history.events(for: deviceID).first?.deviceName, deviceName)
    }

    func test_record_capturesKind() {
        history.record(.otaComplete, device: fakeDevice, detail: "v2.5.0")
        let event = history.events(for: deviceID).first
        XCTAssertEqual(event?.kind, .otaComplete)
        XCTAssertEqual(event?.detail, "v2.5.0")
    }

    func test_record_timestampIsRecent() {
        history.record(.connected, device: fakeDevice)
        let age = Date().timeIntervalSince(history.events(for: deviceID).first!.timestamp)
        XCTAssertLessThan(age, 1.0)
    }

    func test_events_filteredByDeviceID() {
        let otherDevice = HatchDevice(simulatorID: UUID(), name: "Other", rssi: -70)
        history.record(.connected,    device: fakeDevice)
        history.record(.connected,    device: otherDevice)
        history.record(.disconnected, device: fakeDevice)

        let mine = history.events(for: deviceID)
        XCTAssertEqual(mine.count, 2)
        XCTAssertTrue(mine.allSatisfy { $0.deviceID == deviceID })
    }

    // MARK: - Duration calculation

    func test_duration_computedForDisconnect() async throws {
        history.record(.connected, device: fakeDevice)
        try await Task.sleep(nanoseconds: 50_000_000)
        history.record(.disconnected, device: fakeDevice)

        let disconnectEvent = history.events(for: deviceID).last { $0.kind == .disconnected }
        XCTAssertNotNil(disconnectEvent?.duration)
        XCTAssertGreaterThan(disconnectEvent!.duration!, 0)
    }

    func test_duration_nilWhenNoConnectEventPrecedes() {
        history.record(.disconnected, device: fakeDevice)
        XCTAssertNil(history.events(for: deviceID).first?.duration)
    }

    // MARK: - Session count

    func test_sessionCount_countsConnectAndReconnect() {
        history.record(.connected,    device: fakeDevice)
        history.record(.disconnected, device: fakeDevice)
        history.record(.reconnected,  device: fakeDevice)
        XCTAssertEqual(history.sessionCount(for: deviceID), 2)
    }

    func test_sessionCount_zeroForFreshDevice() {
        XCTAssertEqual(history.sessionCount(for: UUID()), 0)
    }

    // MARK: - Total connected time (inject via @testable direct mutation)

    func test_totalConnectedTime_sumsDurations() {
        var e1 = ConnectionEvent(deviceName: deviceName, deviceID: deviceID, kind: .disconnected)
        e1.duration = 60.0
        var e2 = ConnectionEvent(deviceName: deviceName, deviceID: deviceID, kind: .disconnected)
        e2.duration = 90.0
        history.events.append(contentsOf: [e1, e2])

        XCTAssertEqual(history.totalConnectedTime(for: deviceID), 150.0, accuracy: 0.001)
    }

    func test_totalConnectedTime_zeroWhenNoDisconnects() {
        history.record(.connected, device: fakeDevice)
        XCTAssertEqual(history.totalConnectedTime(for: deviceID), 0.0)
    }

    // MARK: - RSSI ring buffer

    func test_recordRSSI_appendsSample() {
        history.recordRSSI(-65, deviceID: deviceID)
        XCTAssertEqual(history.rssiSamples(for: deviceID).count, 1)
    }

    func test_recordRSSI_capsAt120Samples() {
        for _ in 0..<130 {
            history.recordRSSI(-60, deviceID: deviceID)
        }
        XCTAssertLessThanOrEqual(history.rssiSamples(for: deviceID).count, 120)
    }

    func test_recordRSSI_separatePerDevice() {
        let otherID = UUID()
        history.recordRSSI(-60, deviceID: deviceID)
        history.recordRSSI(-70, deviceID: otherID)
        history.recordRSSI(-80, deviceID: deviceID)
        XCTAssertEqual(history.rssiSamples(for: deviceID).count, 2)
        XCTAssertEqual(history.rssiSamples(for: otherID).count, 1)
    }

    func test_recordRSSI_preservesLatestSamples() {
        for i in 0..<125 {
            history.recordRSSI(-50 - i, deviceID: deviceID)
        }
        let samples = history.rssiSamples(for: deviceID)
        XCTAssertEqual(samples.count, 120)
        XCTAssertTrue(samples.contains { $0.rssi == -174 })
    }

    // MARK: - Clear history

    func test_clearHistory_forSpecificDevice() {
        let otherID     = UUID()
        let otherDevice = HatchDevice(simulatorID: otherID, name: "Other", rssi: -70)
        history.record(.connected, device: fakeDevice)
        history.record(.connected, device: otherDevice)
        history.recordRSSI(-60, deviceID: deviceID)
        history.recordRSSI(-70, deviceID: otherID)

        history.clearHistory(for: deviceID)

        XCTAssertTrue(history.events(for: deviceID).isEmpty)
        XCTAssertTrue(history.rssiSamples(for: deviceID).isEmpty)
        XCTAssertFalse(history.events(for: otherID).isEmpty)
        XCTAssertFalse(history.rssiSamples(for: otherID).isEmpty)
    }

    func test_clearHistory_allDevices() {
        history.record(.connected, device: fakeDevice)
        history.recordRSSI(-60, deviceID: deviceID)
        history.clearHistory()
        XCTAssertTrue(history.events.isEmpty)
        XCTAssertTrue(history.rssiSamples.isEmpty)
    }

    // MARK: - ConnectionEvent.Kind

    func test_kind_symbolNonEmpty() {
        let kinds: [ConnectionEvent.Kind] = [
            .connected, .disconnected, .dropped,
            .reconnected, .otaStarted, .otaComplete, .otaFailed, .provisioned
        ]
        for kind in kinds {
            XCTAssertFalse(kind.symbol.isEmpty, "Symbol empty for \(kind.rawValue)")
        }
    }

    func test_kind_isError() {
        XCTAssertTrue(ConnectionEvent.Kind.dropped.isError)
        XCTAssertTrue(ConnectionEvent.Kind.otaFailed.isError)
        XCTAssertFalse(ConnectionEvent.Kind.connected.isError)
        XCTAssertFalse(ConnectionEvent.Kind.otaComplete.isError)
        XCTAssertFalse(ConnectionEvent.Kind.provisioned.isError)
    }

    // MARK: - ConnectionEvent formatting

    func test_formattedDuration_nil_whenNoDuration() {
        let event = ConnectionEvent(deviceName: "X", deviceID: UUID(), kind: .connected)
        XCTAssertNil(event.formattedDuration)
    }

    func test_formattedDuration_minutesAndSeconds() {
        var event = ConnectionEvent(deviceName: "X", deviceID: UUID(), kind: .disconnected)
        event.duration = 125.0
        XCTAssertEqual(event.formattedDuration, "2m 5s")
    }

    func test_formattedDuration_secondsOnly() {
        var event = ConnectionEvent(deviceName: "X", deviceID: UUID(), kind: .disconnected)
        event.duration = 45.0
        XCTAssertEqual(event.formattedDuration, "45s")
    }

    func test_formattedDuration_hours() {
        var event = ConnectionEvent(deviceName: "X", deviceID: UUID(), kind: .disconnected)
        event.duration = 3661.0
        XCTAssertTrue(event.formattedDuration?.contains("h") ?? false)
    }

    func test_formattedTime_nonEmpty() {
        let event = ConnectionEvent(deviceName: "X", deviceID: UUID(), kind: .connected)
        XCTAssertFalse(event.formattedTime.isEmpty)
    }

    // MARK: - RSSISample uniqueness

    func test_rssiSamples_haveUniqueIDs() {
        history.recordRSSI(-60, deviceID: deviceID)
        history.recordRSSI(-61, deviceID: deviceID)
        let ids = Set(history.rssiSamples(for: deviceID).map(\.id))
        XCTAssertEqual(ids.count, history.rssiSamples(for: deviceID).count)
    }
}
