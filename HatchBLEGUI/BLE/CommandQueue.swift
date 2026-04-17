import CoreBluetooth
import Foundation

struct BLECommand {
    let characteristic  : CBCharacteristic
    let data            : Data
    let writeType       : CBCharacteristicWriteType
    let timeout         : TimeInterval
    let completion      : ((Error?) -> Void)?
}

@MainActor
final class BLECommandQueue: ObservableObject {

    @Published private(set) var pendingCount: Int = 0

    private let log = BLELogger.shared
    private var queue: [BLECommand] = []
    private var isExecuting = false
    private var currentTimeoutTask: Task<Void, Never>?

    // Called by HatchBLEManager when a .withResponse write ACKs
    func didReceiveWriteAck(error: Error?) {
        currentTimeoutTask?.cancel()
        currentTimeoutTask = nil
        let completed = queue.isEmpty ? nil : queue.removeFirst()
        if let error {
            log.warn(.queue, "Write ACK error: \(error.localizedDescription)")
        } else {
            log.debug(.queue, "Write ACK received")
        }
        completed?.completion?(error)
        isExecuting = false
        pendingCount = queue.count
        executeNext()
    }

    func enqueue(_ command: BLECommand, peripheral: CBPeripheral) {
        if command.writeType == .withoutResponse {
            peripheral.writeValue(command.data, for: command.characteristic, type: .withoutResponse)
            command.completion?(nil)
            return
        }
        queue.append(command)
        pendingCount = queue.count
        log.debug(.queue, "Command enqueued — \(pendingCount) pending")
        if !isExecuting { executeNext(peripheral: peripheral) }
    }

    func enqueue(characteristic: CBCharacteristic,
                 data: Data,
                 writeType: CBCharacteristicWriteType = .withResponse,
                 timeout: TimeInterval = 5.0,
                 peripheral: CBPeripheral) async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            let command = BLECommand(
                characteristic: characteristic,
                data: data,
                writeType: writeType,
                timeout: timeout,
                completion: { error in
                    if let error { continuation.resume(throwing: error) }
                    else { continuation.resume() }
                }
            )
            enqueue(command, peripheral: peripheral)
        }
    }

    func flush() {
        currentTimeoutTask?.cancel()
        currentTimeoutTask = nil
        log.warn(.queue, "Queue flushed — \(queue.count) commands dropped")
        queue.removeAll()
        isExecuting = false
        pendingCount = 0
    }

    private func executeNext(peripheral: CBPeripheral? = nil) {
        guard !isExecuting, let command = queue.first else { return }
        guard let peripheral = peripheral ?? command.characteristic.service?.peripheral else { return }
        isExecuting = true
        log.debug(.queue, "Executing write — \(command.data.count) bytes to \(command.characteristic.uuid)")
        peripheral.writeValue(command.data, for: command.characteristic, type: .withResponse)
        let timeout = command.timeout
        currentTimeoutTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(timeout * 1_000_000_000))
            guard !Task.isCancelled else { return }
            if let self {
                await self.didReceiveWriteAck(error: BLEError.writeTimeout)
            }
        }
    }
}
