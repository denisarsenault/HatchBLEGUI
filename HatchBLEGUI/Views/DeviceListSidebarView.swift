import SwiftUI

struct DeviceListSidebarView: View {
    @EnvironmentObject var bleManager: HatchBLEManager
    @Binding var selectedDeviceID: UUID?

    private var isScanning: Bool {
        if case .scanning = bleManager.connectionState { return true }
        return false
    }

    var body: some View {
        List(bleManager.discoveredDevices, selection: $selectedDeviceID) { device in
            DeviceSidebarRow(device: device, isConnected: isConnectedTo(device))
                .tag(device.id)
        }
        .listStyle(.sidebar)
        .overlay {
            if bleManager.discoveredDevices.isEmpty {
                VStack(spacing: 10) {
                    if isScanning {
                        ProgressView()
                        Text("Scanning…")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    } else {
                        Image(systemName: "magnifyingglass")
                            .foregroundStyle(.tertiary)
                        Text("No devices found")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .safeAreaInset(edge: .bottom) {
            SidebarStatusFooter()
        }
        .navigationTitle("Devices")
        .navigationSubtitle("\(bleManager.discoveredDevices.count) found")
    }

    private func isConnectedTo(_ device: HatchDevice) -> Bool {
        bleManager.connectionState.peripheral?.identifier == device.id
    }
}

// MARK: - Device Row

struct DeviceSidebarRow: View {
    let device: HatchDevice
    let isConnected: Bool

    var body: some View {
        HStack(spacing: 10) {
            // Connection indicator dot
            Circle()
                .fill(isConnected ? Color.green : Color.secondary.opacity(0.4))
                .frame(width: 8, height: 8)
                .overlay {
                    if isConnected {
                        Circle()
                            .fill(Color.green.opacity(0.3))
                            .frame(width: 14, height: 14)
                    }
                }

            VStack(alignment: .leading, spacing: 2) {
                Text(device.name)
                    .font(.body)
                    .fontWeight(isConnected ? .semibold : .regular)
                    .lineLimit(1)

                HStack(spacing: 6) {
                    RSSIIndicator(rssi: device.rssi)
                    Text("\(device.rssi) dBm")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                }
            }

            Spacer()

            if isConnected {
                Text("Connected")
                    .font(.caption2)
                    .fontWeight(.medium)
                    .foregroundStyle(.green)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Color.green.opacity(0.12))
                    .clipShape(Capsule())
            }
        }
        .padding(.vertical, 2)
        .contentShape(Rectangle())
    }
}

// MARK: - RSSI Signal Bars

struct RSSIIndicator: View {
    let rssi: Int

    private var bars: Int {
        switch rssi {
        case -50...0:       return 4
        case -65 ... -51:   return 3
        case -75 ... -66:   return 2
        default:            return 1
        }
    }

    private var color: Color {
        switch bars {
        case 4: return .green
        case 3: return .green
        case 2: return .orange
        default: return .red
        }
    }

    var body: some View {
        HStack(alignment: .bottom, spacing: 1.5) {
            ForEach(1...4, id: \.self) { bar in
                RoundedRectangle(cornerRadius: 1)
                    .fill(bar <= bars ? color : Color.secondary.opacity(0.3))
                    .frame(width: 3, height: CGFloat(bar) * 3)
            }
        }
    }
}

// MARK: - Sidebar Footer

struct SidebarStatusFooter: View {
    @EnvironmentObject var bleManager: HatchBLEManager

    private var isScanning: Bool {
        if case .scanning = bleManager.connectionState { return true }
        return false
    }

    var body: some View {
        Divider()
        HStack(spacing: 8) {
            if isScanning {
                ProgressView().scaleEffect(0.6).frame(width: 14)
            } else {
                Image(systemName: bleManager.connectionState.isConnected
                      ? "checkmark.circle.fill" : "circle")
                    .font(.caption)
                    .foregroundStyle(bleManager.connectionState.isConnected ? .green : .secondary)
            }

            Text(bleManager.connectionState.displayName)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)

            Spacer()

            if let name = bleManager.connectedDeviceName {
                Text(name)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Color(NSColor.controlBackgroundColor))
    }
}
