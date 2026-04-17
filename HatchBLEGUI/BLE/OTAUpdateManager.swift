import CoreBluetooth
import Foundation

enum OTAResponse: UInt8 {
    case ready          = 0x01
    case checksumOK     = 0x03
    case checksumFailed = 0x04
    case offset         = 0x05
}

@MainActor
final class OTAUpdateManager {

    weak var manager: HatchBLEManager?
    private let log = BLELogger.shared

    private enum OTAState { case idle, waitingForReady, transferring, waitingForChecksum }
    private var state: OTAState = .idle

    private var firmware:     Data = Data()
    private var mtu:          Int  = 20
    private var peripheral:   CBPeripheral?
    private var controlChar:  CBCharacteristic?
    private var dataChar:     CBCharacteristic?

    private var completionContinuation: CheckedContinuation<Void, Error>?
    private var readyContinuation:      CheckedContinuation<Void, Error>?
    private var offsetContinuation:     CheckedContinuation<Int, Error>?

    // MARK: - Public

    func performUpdate(firmware: Data, peripheral: CBPeripheral,
                       controlChar: CBCharacteristic, dataChar: CBCharacteristic,
                       mtu: Int) async throws {
        guard case .idle = state else { throw BLEError.otaInProgress }
        self.firmware = firmware; self.peripheral = peripheral
        self.controlChar = controlChar; self.dataChar = dataChar; self.mtu = mtu

        log.info(.ota, "Starting OTA — \(firmware.count) bytes, MTU=\(mtu), \((firmware.count + mtu - 1) / mtu) packets")
        let offset = try await queryResumeOffset(peripheral: peripheral, controlChar: controlChar)
        if offset > 0 { log.info(.ota, "Resuming from offset \(offset)") }
        try await beginTransfer(from: offset)
    }

    // MARK: - Delegate callbacks

    func didReceiveControlNotification(data: Data) {
        guard let code = data.first, let response = OTAResponse(rawValue: code) else { return }
        switch response {
        case .ready:
            log.info(.ota, "Device ready — starting data transfer")
            readyContinuation?.resume(); readyContinuation = nil
        case .checksumOK:
            log.info(.ota, "Checksum verified — device rebooting")
            manager?.otaProgress = 1.0
            state = .idle
            completionContinuation?.resume(); completionContinuation = nil
        case .checksumFailed:
            log.error(.ota, "Checksum mismatch — firmware corrupted")
            state = .idle
            completionContinuation?.resume(throwing: BLEError.otaChecksumMismatch)
            completionContinuation = nil
        case .offset:
            if data.count >= 5 {
                let offset = Int(data[1]) | Int(data[2]) << 8 | Int(data[3]) << 16 | Int(data[4]) << 24
                offsetContinuation?.resume(returning: offset); offsetContinuation = nil
            }
        }
    }

    func didReceiveWriteAck(error: Error?) {}

    // MARK: - Private

    private func queryResumeOffset(peripheral: CBPeripheral, controlChar: CBCharacteristic) async throws -> Int {
        return try await withCheckedThrowingContinuation { cont in
            offsetContinuation = cont
            peripheral.writeValue(Data.hatchCommand(opcode: OTACommand.queryOffset.rawValue),
                                  for: controlChar, type: .withResponse)
            Task {
                try? await Task.sleep(nanoseconds: 3_000_000_000)
                if self.offsetContinuation != nil { self.offsetContinuation?.resume(returning: 0); self.offsetContinuation = nil }
            }
        }
    }

    private func beginTransfer(from startOffset: Int) async throws {
        guard let peripheral, let controlChar else { throw BLEError.notReady }
        let size = UInt32(firmware.count)
        let sizeBytes: [UInt8] = [UInt8(size & 0xFF), UInt8((size >> 8) & 0xFF),
                                   UInt8((size >> 16) & 0xFF), UInt8((size >> 24) & 0xFF)]
        state = .waitingForReady
        try await withCheckedThrowingContinuation { (cont: CheckedContinuation<Void, Error>) in
            readyContinuation = cont
            peripheral.writeValue(Data.hatchCommand(opcode: OTACommand.begin.rawValue, payload: sizeBytes),
                                  for: controlChar, type: .withResponse)
        }
        try await transferData(peripheral: peripheral, from: startOffset)
    }

    private func transferData(peripheral: CBPeripheral, from startOffset: Int) async throws {
        guard let dataChar, let controlChar else { throw BLEError.notReady }
        var offset = startOffset; let total = firmware.count
        state = .transferring
        while offset < total {
            let end = min(offset + mtu, total)
            peripheral.writeValue(firmware.subdata(in: offset..<end), for: dataChar, type: .withoutResponse)
            offset = end
            let progress = Double(offset) / Double(total)
            manager?.otaProgress = progress
            if offset % (mtu * 100) == 0 {
                log.debug(.ota, "Transfer progress: \(Int(progress * 100))% (\(offset)/\(total) bytes)")
                await Task.yield()
            }
        }
        log.info(.ota, "Data transfer complete — sending CRC32")
        state = .waitingForChecksum
        let crc = crc32(firmware)
        let crcBytes: [UInt8] = [UInt8(crc & 0xFF), UInt8((crc >> 8) & 0xFF),
                                  UInt8((crc >> 16) & 0xFF), UInt8((crc >> 24) & 0xFF)]
        try await withCheckedThrowingContinuation { (cont: CheckedContinuation<Void, Error>) in
            completionContinuation = cont
            peripheral.writeValue(Data.hatchCommand(opcode: OTACommand.complete.rawValue, payload: crcBytes),
                                  for: controlChar, type: .withResponse)
        }
    }

    private func crc32(_ data: Data) -> UInt32 {
        var crc: UInt32 = 0xFFFFFFFF
        for byte in data { crc ^= UInt32(byte); for _ in 0..<8 { crc = crc & 1 == 1 ? (crc >> 1) ^ 0xEDB88320 : crc >> 1 } }
        return ~crc
    }
}
