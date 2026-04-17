import XCTest
@testable import HatchBLEGUI

// MARK: - BLELoggerTests
//
// Tests BLELogger's filtering API, buffer cap, and export format.
// BLELogger is a @MainActor singleton so tests run on the main actor.

@MainActor
final class BLELoggerTests: XCTestCase {

    private var logger: BLELogger!

    override func setUp() async throws {
        try await super.setUp()
        // Create a fresh instance for isolation — can't reinit shared, so we test
        // the shared instance after a clear. Tests run serially so this is safe.
        logger = BLELogger.shared
        logger.clear()
    }

    // MARK: - Basic logging

    func test_log_appendsEntry() {
        logger.info(.ble, "Test message")
        XCTAssertEqual(logger.entries.count, 1)
    }

    func test_log_correctLevel() {
        logger.warn(.ble, "Warning message")
        XCTAssertEqual(logger.entries.last?.level, .warning)
    }

    func test_log_correctCategory() {
        logger.info(.ota, "OTA message")
        XCTAssertEqual(logger.entries.last?.category, .ota)
    }

    func test_log_timestampIsRecent() {
        logger.info(.ble, "Timestamped")
        let age = Date().timeIntervalSince(logger.entries.last!.timestamp)
        XCTAssertLessThan(age, 1.0)  // should be <1s old
    }

    func test_convenience_debug() {
        logger.debug(.queue, "debug msg")
        XCTAssertEqual(logger.entries.last?.level, .debug)
    }

    func test_convenience_error() {
        logger.error(.ble, "error msg")
        XCTAssertEqual(logger.entries.last?.level, .error)
    }

    // MARK: - Clear

    func test_clear_removesAllEntries() {
        logger.info(.ble, "entry 1")
        logger.info(.ble, "entry 2")
        logger.clear()
        // clear() appends one "Log cleared" entry
        XCTAssertEqual(logger.entries.count, 1)
        XCTAssertEqual(logger.entries.first?.message, "Log cleared")
    }

    // MARK: - Filtering

    func test_filtered_byLevel_returnsOnlyMatchingLevel() {
        logger.info(.ble,  "info msg")
        logger.warn(.ble,  "warn msg")
        logger.error(.ble, "error msg")

        let warns = logger.filtered(level: .warning, category: nil, search: "")
        XCTAssertTrue(warns.allSatisfy { $0.level == .warning })
        XCTAssertEqual(warns.count, 1)
    }

    func test_filtered_byCategory_returnsOnlyMatchingCategory() {
        logger.info(.ble,   "BLE message")
        logger.info(.ota,   "OTA message")
        logger.info(.queue, "Queue message")

        let otaOnly = logger.filtered(level: nil, category: .ota, search: "")
        XCTAssertTrue(otaOnly.allSatisfy { $0.category == .ota })
    }

    func test_filtered_bySearch_caseInsensitive() {
        logger.info(.ble, "RSSI dropped to -88 dBm")
        logger.info(.ble, "Volume set to 75")

        let results = logger.filtered(level: nil, category: nil, search: "rssi")
        XCTAssertEqual(results.count, 1)
        XCTAssertTrue(results.first?.message.contains("RSSI") ?? false)
    }

    func test_filtered_noFilter_returnsAll() {
        logger.info(.ble,   "A")
        logger.info(.ota,   "B")
        logger.warn(.queue, "C")

        let all = logger.filtered(level: nil, category: nil, search: "")
        // +1 for the "Log cleared" entry from setUp
        XCTAssertEqual(all.count, 4)
    }

    func test_filtered_combinedLevelAndCategory() {
        logger.info(.ble,   "BLE info")
        logger.warn(.ble,   "BLE warn")
        logger.info(.ota,   "OTA info")
        logger.warn(.ota,   "OTA warn")

        let bleWarns = logger.filtered(level: .warning, category: .ble, search: "")
        XCTAssertEqual(bleWarns.count, 1)
        XCTAssertEqual(bleWarns.first?.message, "BLE warn")
    }

    func test_filtered_emptyResults_whenNoMatch() {
        logger.info(.ble, "nothing interesting here")
        let results = logger.filtered(level: nil, category: nil, search: "xyzzy_not_found")
        XCTAssertTrue(results.isEmpty)
    }

    // MARK: - Export

    func test_exportText_formatsEachLine() {
        logger.info(.ble, "Test export line")
        let text = logger.exportText()
        let lines = text.components(separatedBy: "\n").filter { !$0.isEmpty }
        XCTAssertFalse(lines.isEmpty)
        // Each line should contain level and category tags
        for line in lines {
            XCTAssertTrue(line.contains("[BLE]") || line.contains("[SYS]"))
        }
    }

    func test_exportText_containsMessage() {
        let msg = "unique_export_message_\(UUID())"
        logger.info(.wifi, msg)
        XCTAssertTrue(logger.exportText().contains(msg))
    }

    // MARK: - LogEntry formatting

    func test_logEntry_formattedTime_isNonEmpty() {
        let entry = LogEntry(level: .info, category: .ble, message: "test")
        XCTAssertFalse(entry.formattedTime.isEmpty)
    }

    func test_logEntry_levelLabel_isUppercase() {
        for level in LogEntry.Level.allCases {
            XCTAssertEqual(level.label, level.rawValue.uppercased())
        }
    }

    func test_logEntry_allCategoriesHaveRawValues() {
        for cat in LogEntry.Category.allCases {
            XCTAssertFalse(cat.rawValue.isEmpty)
        }
    }

    func test_logEntry_allLevelsHaveSymbols() {
        for level in LogEntry.Level.allCases {
            XCTAssertFalse(level.symbol.isEmpty)
        }
    }
}
