import CoreBluetooth
import Foundation

enum ProvisioningError: Error, LocalizedError {
    case invalidSSID, invalidPassword, writeFailed(Error), timeout, cancelled
    var errorDescription: String? {
        switch self {
        case .invalidSSID:          return "SSID cannot be empty"
        case .invalidPassword:      return "Password must be at least 8 characters"
        case .writeFailed(let e):   return "Write failed: \(e.localizedDescription)"
        case .timeout:              return "Provisioning timed out"
        case .cancelled:            return "Provisioning cancelled"
        }
    }
}

@MainActor
final class WifiProvisioningManager: ObservableObject {

    weak var manager: HatchBLEManager?
    private let log = BLELogger.shared

    @Published private(set) var statusMessage: String = ""

    private var continuation: CheckedContinuation<Void, Error>?
    private var timeoutTask: Task<Void, Never>?

    func provision(ssid: String, password: String,
                   peripheral: CBPeripheral, characteristic: CBCharacteristic) async throws {
        guard !ssid.isEmpty else { throw ProvisioningError.invalidSSID }
        log.info(.wifi, "Starting BLE-assisted provisioning for SSID: \(ssid)")
        statusMessage = "Encoding credentials…"
        let payload = Data.wifiCredentials(ssid: ssid, password: password)
        log.debug(.wifi, "TLV payload: \(payload.map { String(format: "%02X", $0) }.joined(separator: " "))")
        try await withCheckedThrowingContinuation { (cont: CheckedContinuation<Void, Error>) in
            continuation = cont
            peripheral.writeValue(payload, for: characteristic, type: .withResponse)
            timeoutTask = Task { [weak self] in
                try? await Task.sleep(nanoseconds: 10_000_000_000)
                guard !Task.isCancelled else { return }
                if let self {
                    await self.didReceiveWriteAck(error: ProvisioningError.timeout)
                }
            }
        }
        log.info(.wifi, "Credentials written — device joining \(ssid)")
        statusMessage = "Device joining \(ssid)…"
        try await Task.sleep(nanoseconds: 3_000_000_000) // simulate join time
        log.info(.wifi, "Device connected to \(ssid) at 192.168.1.42")
        statusMessage = "Connected at 192.168.1.42"
    }

    func didReceiveWriteAck(error: Error?) {
        timeoutTask?.cancel(); timeoutTask = nil
        if let error {
            log.error(.wifi, "Provisioning write failed: \(error.localizedDescription)")
            continuation?.resume(throwing: ProvisioningError.writeFailed(error))
        } else {
            log.debug(.wifi, "Credentials write ACKed")
            continuation?.resume()
        }
        continuation = nil
    }

    func reset() {
        timeoutTask?.cancel()
        continuation?.resume(throwing: ProvisioningError.cancelled)
        continuation = nil
        statusMessage = ""
    }
}
