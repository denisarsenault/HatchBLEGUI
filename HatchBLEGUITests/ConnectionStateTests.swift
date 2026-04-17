import XCTest
import CoreBluetooth
@testable import HatchBLEGUI

// MARK: - ConnectionStateTests
//
// Tests every ConnectionState case, its computed properties,
// and the Equatable conformance used by SwiftUI .onChange.

final class ConnectionStateTests: XCTestCase {

    // A throwaway peripheral reference for states that carry one.
    // We only need the type — no real BLE operations happen in tests.
    private let stub = MockCBPeripheral.shared

    // MARK: - displayName

    func test_displayName_disconnected() {
        XCTAssertEqual(ConnectionState.disconnected.displayName, "Disconnected")
    }

    func test_displayName_scanning() {
        XCTAssertEqual(ConnectionState.scanning.displayName, "Scanning…")
    }

    func test_displayName_connecting() {
        XCTAssertEqual(ConnectionState.connecting(stub).displayName, "Connecting…")
    }

    func test_displayName_discoveringServices() {
        XCTAssertEqual(ConnectionState.discoveringServices(stub).displayName, "Discovering services…")
    }

    func test_displayName_discoveringCharacteristics() {
        XCTAssertEqual(ConnectionState.discoveringCharacteristics(stub).displayName, "Discovering characteristics…")
    }

    func test_displayName_ready() {
        XCTAssertEqual(ConnectionState.ready(stub).displayName, "Connected")
    }

    func test_displayName_error() {
        let state = ConnectionState.error(.notReady)
        XCTAssertTrue(state.displayName.hasPrefix("Error:"))
    }

    // MARK: - isConnected

    func test_isConnected_onlyTrueForReady() {
        XCTAssertFalse(ConnectionState.disconnected.isConnected)
        XCTAssertFalse(ConnectionState.scanning.isConnected)
        XCTAssertFalse(ConnectionState.connecting(stub).isConnected)
        XCTAssertFalse(ConnectionState.discoveringServices(stub).isConnected)
        XCTAssertFalse(ConnectionState.discoveringCharacteristics(stub).isConnected)
        XCTAssertTrue(ConnectionState.ready(stub).isConnected)
        XCTAssertFalse(ConnectionState.error(.notReady).isConnected)
    }

    // MARK: - isActive

    func test_isActive_duringTransientStates() {
        XCTAssertFalse(ConnectionState.disconnected.isActive)
        XCTAssertTrue(ConnectionState.scanning.isActive)
        XCTAssertTrue(ConnectionState.connecting(stub).isActive)
        XCTAssertTrue(ConnectionState.discoveringServices(stub).isActive)
        XCTAssertTrue(ConnectionState.discoveringCharacteristics(stub).isActive)
        XCTAssertFalse(ConnectionState.ready(stub).isActive)
        XCTAssertFalse(ConnectionState.error(.notReady).isActive)
    }

    // MARK: - peripheral

    func test_peripheral_nilForNonPeripheralStates() {
        XCTAssertNil(ConnectionState.disconnected.peripheral)
        XCTAssertNil(ConnectionState.scanning.peripheral)
        XCTAssertNil(ConnectionState.error(.notReady).peripheral)
    }

    func test_peripheral_presentForConnectedStates() {
        XCTAssertNotNil(ConnectionState.connecting(stub).peripheral)
        XCTAssertNotNil(ConnectionState.discoveringServices(stub).peripheral)
        XCTAssertNotNil(ConnectionState.discoveringCharacteristics(stub).peripheral)
        XCTAssertNotNil(ConnectionState.ready(stub).peripheral)
    }

    // MARK: - Equatable

    func test_equatable_sameCase() {
        XCTAssertEqual(ConnectionState.disconnected, .disconnected)
        XCTAssertEqual(ConnectionState.scanning, .scanning)
        XCTAssertEqual(ConnectionState.ready(stub), .ready(stub))
    }

    func test_equatable_differentCase() {
        XCTAssertNotEqual(ConnectionState.disconnected, .scanning)
        XCTAssertNotEqual(ConnectionState.ready(stub), .disconnected)
        XCTAssertNotEqual(ConnectionState.scanning, .connecting(stub))
    }

    // MARK: - BLEError descriptions

    func test_bleError_notReady_hasDescription() {
        let err = BLEError.notReady
        XCTAssertFalse(err.errorDescription?.isEmpty ?? true)
    }

    func test_bleError_writeTimeout_hasDescription() {
        let err = BLEError.writeTimeout
        XCTAssertEqual(err.errorDescription, "Write timed out")
    }

    func test_bleError_otaChecksumMismatch_hasDescription() {
        let err = BLEError.otaChecksumMismatch
        XCTAssertFalse(err.errorDescription?.isEmpty ?? true)
    }

    func test_bleError_bluetoothUnavailable_includesStateCode() {
        let err = BLEError.bluetoothUnavailable(.poweredOff)
        XCTAssertTrue(err.errorDescription?.contains("4") ?? false) // rawValue of .poweredOff
    }
}
