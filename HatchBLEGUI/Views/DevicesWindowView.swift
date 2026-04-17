import SwiftUI

struct DevicesWindowView: View {
    @EnvironmentObject var bleManager: HatchBLEManager
    @EnvironmentObject var simulator:  SimulatorEngine
    @Environment(\.openWindow)    private var openWindow
    @State private var selectedDeviceID: UUID?

    private var simManager: SimulatorBLEManager? { bleManager as? SimulatorBLEManager }

    private var selectedDevice: HatchDevice? {
        bleManager.discoveredDevices.first { $0.id == selectedDeviceID }
    }

    var body: some View {
        NavigationSplitView(columnVisibility: .constant(.all)) {
            DeviceListSidebarView(selectedDeviceID: $selectedDeviceID)
                .navigationSplitViewColumnWidth(min: 220, ideal: 260, max: 320)
        } detail: {
            if let device = selectedDevice {
                DeviceDetailView(device: device)
            } else {
                EmptyDetailView()
            }
        }
        .toolbar {
            // ── Left side: simulator badge ────────────────────────────
            ToolbarItem(placement: .navigation) {
                if simulator.isSimulating {
                    SimulatorBadge(engine: simulator)
                        .environmentObject(bleManager)
                }
            }

            ToolbarItemGroup(placement: .primaryAction) {
                // Scan / Stop toggle
                Button {
                    if case .scanning = bleManager.connectionState {
                        bleManager.stopScanning()
                    } else {
                        bleManager.startScanning()
                    }
                } label: {
                    if case .scanning = bleManager.connectionState {
                        Label("Stop", systemImage: "stop.circle")
                    } else {
                        Label("Scan", systemImage: "antenna.radiowaves.left.and.right")
                    }
                }
                .disabled(bleManager.connectionState.isConnected)

                // Disconnect
                if bleManager.connectionState.isConnected {
                    Button {
                        bleManager.disconnect()
                    } label: {
                        Label("Disconnect", systemImage: "xmark.circle")
                    }
                    .foregroundStyle(.red)
                }

                Divider()

                // Simulator toggle
                Button {
                    simManager?.toggleSimulator()
                } label: {
                    Label(simulator.isSimulating ? "Real BLE" : "Simulator",
                          systemImage: simulator.isSimulating ? "antenna.radiowaves.left.and.right" : "cpu")
                }
                .help(simulator.isSimulating
                      ? "Switch to real Bluetooth hardware (⌘⌥S)"
                      : "Switch to simulator mode — no hardware required (⌘⌥S)")

                Divider()

                // Open log window
                Button {
                    openWindow(id: "log-window")
                } label: {
                    Label("Log", systemImage: "doc.text.magnifyingglass")
                }
                .help("Open BLE Activity Log (⌘⇧L)")
            }
        }
    }
}

// MARK: - Empty Detail State

struct EmptyDetailView: View {
    @EnvironmentObject var bleManager: HatchBLEManager
    private var simManager: SimulatorBLEManager? { bleManager as? SimulatorBLEManager }

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "antenna.radiowaves.left.and.right.slash")
                .font(.system(size: 48))
                .foregroundStyle(.secondary)

            Text("No Device Selected")
                .font(.title2)
                .foregroundStyle(.primary)

            Text(bleManager.discoveredDevices.isEmpty
                 ? "Start scanning to discover nearby Hatch devices."
                 : "Select a device from the sidebar to view controls.")
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 280)

            HStack(spacing: 10) {
                if bleManager.discoveredDevices.isEmpty {
                    Button("Start Scanning") {
                        bleManager.startScanning()
                    }
                    .buttonStyle(.borderedProminent)
                }

                if let simMgr = simManager {
                    Button(simMgr.simulator.isSimulating ? "Disable Simulator" : "Enable Simulator") {
                        simMgr.toggleSimulator()
                    }
                    .buttonStyle(.bordered)
                }
            }
            .padding(.top, 4)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(NSColor.controlBackgroundColor))
    }
}
