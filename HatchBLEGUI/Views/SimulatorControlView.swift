import SwiftUI

// MARK: - SimulatorBadge
// Shown in the main window toolbar when simulator is active.
// Tapping opens the SimulatorControlPanel popover.

struct SimulatorBadge: View {
    @ObservedObject var engine: SimulatorEngine
    @State private var showPanel = false

    var body: some View {
        Button {
            showPanel.toggle()
        } label: {
            HStack(spacing: 5) {
                Image(systemName: "cpu")
                    .font(.caption)
                Text("SIM")
                    .font(.caption)
                    .fontWeight(.semibold)
                Circle()
                    .fill(engine.connectedDevice != nil ? Color.green : Color.orange)
                    .frame(width: 6, height: 6)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(Color.orange.opacity(0.15))
            .foregroundStyle(.orange)
            .clipShape(Capsule())
            .overlay(Capsule().strokeBorder(Color.orange.opacity(0.4), lineWidth: 0.5))
        }
        .buttonStyle(.plain)
        .help("Simulator active — click for controls")
        .popover(isPresented: $showPanel, arrowEdge: .bottom) {
            SimulatorControlPanel(engine: engine)
        }
    }
}

// MARK: - SimulatorControlPanel
// Popover with simulator controls and a live device state readout.

struct SimulatorControlPanel: View {
    @ObservedObject var engine: SimulatorEngine
    @EnvironmentObject var bleManager: HatchBLEManager

    private var simManager: SimulatorBLEManager? { bleManager as? SimulatorBLEManager }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Header
            HStack {
                Image(systemName: "cpu.fill")
                    .foregroundStyle(.orange)
                Text("BLE Simulator")
                    .font(.headline)
                Spacer()
                Text("ACTIVE")
                    .font(.caption2)
                    .fontWeight(.semibold)
                    .foregroundStyle(.orange)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Color.orange.opacity(0.12))
                    .clipShape(Capsule())
            }
            .padding(.horizontal, 16)
            .padding(.top, 14)
            .padding(.bottom, 10)

            Divider()

            ScrollView {
                VStack(alignment: .leading, spacing: 12) {

                    // Virtual devices
                    GroupBox("Virtual Devices") {
                        VStack(alignment: .leading, spacing: 6) {
                            ForEach(engine.devices) { device in
                                SimDeviceRow(device: device,
                                             isConnected: engine.connectedDevice?.id == device.id)
                            }
                            if engine.devices.isEmpty {
                                Text("No devices yet — start scanning")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }

                    // Connected device state
                    if let connected = engine.connectedDevice {
                        GroupBox("Live State — \(connected.name)") {
                            VStack(alignment: .leading, spacing: 6) {
                                SimStatRow("Playing",    value: connected.isPlaying ? "Yes" : "No",
                                           color: connected.isPlaying ? .green : .secondary)
                                SimStatRow("Volume",     value: "\(connected.volume)%")
                                SimStatRow("Brightness", value: "\(connected.brightness)%")
                                SimStatRow("RSSI",       value: "\(connected.rssi) dBm")
                                HStack(spacing: 6) {
                                    Text("Color").font(.caption).foregroundStyle(.secondary).frame(width: 72, alignment: .leading)
                                    RoundedRectangle(cornerRadius: 3)
                                        .fill(Color(red: Double(connected.red)/255,
                                                    green: Double(connected.green)/255,
                                                    blue: Double(connected.blue)/255))
                                        .frame(width: 48, height: 14)
                                        .overlay(RoundedRectangle(cornerRadius: 3).strokeBorder(Color.primary.opacity(0.1), lineWidth: 0.5))
                                    Text("R:\(connected.red) G:\(connected.green) B:\(connected.blue)")
                                        .font(.caption2).foregroundStyle(.secondary).monospacedDigit()
                                }
                            }
                        }
                    }

                    // Event injection buttons
                    GroupBox("Inject Events") {
                        VStack(alignment: .leading, spacing: 8) {

                            Button("Simulate Drop & Reconnect") {
                                simManager?.simulateDropAndReconnect()
                            }
                            .buttonStyle(.bordered)
                            .disabled(engine.connectedDevice == nil)
                            .frame(maxWidth: .infinity)

                            Button("Simulate Weak Signal Warning") {
                                BLELogger.shared.warn(.ble, "RSSI dropped to -91 dBm — packet loss detected")
                            }
                            .buttonStyle(.bordered)
                            .frame(maxWidth: .infinity)

                            Button("Simulate State Notify Burst") {
                                injectStateBurst()
                            }
                            .buttonStyle(.bordered)
                            .disabled(engine.connectedDevice == nil)
                            .frame(maxWidth: .infinity)

                            Button("Generate Log Noise (50 entries)") {
                                generateLogNoise()
                            }
                            .buttonStyle(.bordered)
                            .frame(maxWidth: .infinity)
                        }
                    }

                    // Deactivate
                    Divider()
                    Button("Deactivate Simulator") {
                        simManager?.toggleSimulator()
                    }
                    .buttonStyle(.bordered)
                    .foregroundStyle(.red)
                    .frame(maxWidth: .infinity)
                    .padding(.bottom, 4)
                }
                .padding(14)
            }
            .frame(width: 320, height: 440)
        }
    }

    // MARK: - Event helpers

    private func injectStateBurst() {
        guard let device = engine.connectedDevice,
              let manager = engine.manager else { return }
        Task {
            for i in 1...5 {
                try? await Task.sleep(nanoseconds: 200_000_000)
                device.volume = UInt8.random(in: 30...80)
                if let payload = device.statePayload {
                    manager.deviceState = payload
                }
                BLELogger.shared.debug(.ble, "State notify burst [\(i)/5] — vol:\(device.volume)")
            }
        }
    }

    private func generateLogNoise() {
        let log = BLELogger.shared
        let messages: [(LogEntry.Level, LogEntry.Category, String)] = [
            (.debug, .ble,   "Characteristic write queued"),
            (.debug, .queue, "Executing write — 4 bytes to 5C853211…"),
            (.debug, .queue, "Write ACK received"),
            (.info,  .ble,   "State notify — playing:true vol:65 bri:80"),
            (.debug, .ble,   "State tick #42 — vol:65 bri:80 playing:true"),
            (.debug, .ble,   "Characteristic write queued"),
            (.debug, .queue, "Command enqueued — 1 pending"),
            (.info,  .ble,   "Set light → RGB(255,200,50)"),
            (.debug, .ble,   "RSSI polled: -58 dBm"),
            (.info,  .ble,   "Set volume → 72"),
        ]
        Task {
            for i in 0..<50 {
                let (level, cat, msg) = messages[i % messages.count]
                log.log(level, cat, msg)
                try? await Task.sleep(nanoseconds: 30_000_000)
            }
        }
    }
}

// MARK: - Sub-views

struct SimDeviceRow: View {
    @ObservedObject var device: SimulatedDevice
    let isConnected: Bool

    var body: some View {
        HStack(spacing: 8) {
            Circle()
                .fill(isConnected ? Color.green : Color.secondary.opacity(0.4))
                .frame(width: 7, height: 7)
            Text(device.name).font(.caption).lineLimit(1)
            Spacer()
            Text("\(device.rssi) dBm")
                .font(.caption2)
                .foregroundStyle(.secondary)
                .monospacedDigit()
        }
    }
}

struct SimStatRow: View {
    let label: String
    let value: String
    var color: Color = .primary

    init(_ label: String, value: String, color: Color = .primary) {
        self.label = label; self.value = value; self.color = color
    }

    var body: some View {
        HStack {
            Text(label).font(.caption).foregroundStyle(.secondary).frame(width: 72, alignment: .leading)
            Text(value).font(.caption).foregroundStyle(color)
        }
    }
}
