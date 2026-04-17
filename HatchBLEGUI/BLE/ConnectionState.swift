import CoreBluetooth

// MARK: - BLE Errors

enum BLEError: Error, LocalizedError {
    case bluetoothUnavailable(CBManagerState)
    case connectionFailed(Error?)
    case serviceDiscoveryFailed(Error?)
    case characteristicDiscoveryFailed(Error?)
    case writeTimeout
    case readTimeout
    case notReady
    case otaInProgress
    case otaChecksumMismatch
    case provisioningFailed(Error?)

    var errorDescription: String? {
        switch self {
        case .bluetoothUnavailable(let s):      return "Bluetooth unavailable (state \(s.rawValue))"
        case .connectionFailed(let e):          return "Connection failed: \(e?.localizedDescription ?? "unknown")"
        case .serviceDiscoveryFailed(let e):    return "Service discovery failed: \(e?.localizedDescription ?? "unknown")"
        case .characteristicDiscoveryFailed(let e): return "Characteristic discovery failed: \(e?.localizedDescription ?? "unknown")"
        case .writeTimeout:                     return "Write timed out"
        case .readTimeout:                      return "Read timed out"
        case .notReady:                         return "Device not ready"
        case .otaInProgress:                    return "OTA update already in progress"
        case .otaChecksumMismatch:              return "OTA checksum mismatch"
        case .provisioningFailed(let e):        return "Provisioning failed: \(e?.localizedDescription ?? "unknown")"
        }
    }
}

// MARK: - Connection State Machine

enum ConnectionState: Equatable {
    case disconnected
    case scanning
    case connecting(CBPeripheral)
    case discoveringServices(CBPeripheral)
    case discoveringCharacteristics(CBPeripheral)
    case ready(CBPeripheral)
    case error(BLEError)

    var displayName: String {
        switch self {
        case .disconnected:                return "Disconnected"
        case .scanning:                    return "Scanning…"
        case .connecting:                  return "Connecting…"
        case .discoveringServices:         return "Discovering services…"
        case .discoveringCharacteristics:  return "Discovering characteristics…"
        case .ready:                       return "Connected"
        case .error(let e):                return "Error: \(e.localizedDescription)"
        }
    }

    var isConnected: Bool {
        if case .ready = self { return true }
        return false
    }

    var isActive: Bool {
        switch self {
        case .scanning, .connecting, .discoveringServices, .discoveringCharacteristics: return true
        default: return false
        }
    }

    var peripheral: CBPeripheral? {
        switch self {
        case .connecting(let p),
             .discoveringServices(let p),
             .discoveringCharacteristics(let p),
             .ready(let p):
            return p
        default: return nil
        }
    }

    static func == (lhs: ConnectionState, rhs: ConnectionState) -> Bool {
        switch (lhs, rhs) {
        case (.disconnected, .disconnected),
             (.scanning, .scanning),
             (.connecting, .connecting),
             (.discoveringServices, .discoveringServices),
             (.discoveringCharacteristics, .discoveringCharacteristics),
             (.ready, .ready),
             (.error, .error):
            return true
        default: return false
        }
    }
}
