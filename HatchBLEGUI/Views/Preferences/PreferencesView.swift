import SwiftUI

// MARK: - AppPreferences
// Persisted via AppStorage / UserDefaults.

final class AppPreferences: ObservableObject {
    static let shared = AppPreferences()
    private init() {}

    @AppStorage("maxReconnectAttempts")  var maxReconnectAttempts: Int    = 5
    @AppStorage("reconnectBackoffCap")   var reconnectBackoffCap: Double  = 30.0
    @AppStorage("commandTimeoutSeconds") var commandTimeoutSeconds: Double = 5.0
    @AppStorage("logBufferSize")         var logBufferSize: Int            = 2000
    @AppStorage("logAutoScroll")         var logAutoScroll: Bool           = true
    @AppStorage("logShowDebug")          var logShowDebug: Bool            = true
    @AppStorage("startInSimMode")        var startInSimMode: Bool          = true
    @AppStorage("mtuTarget")             var mtuTarget: Int                = 512
}

// MARK: - PreferencesView

struct PreferencesView: View {
    @ObservedObject private var prefs = AppPreferences.shared

    var body: some View {
        TabView {
            BLEPrefsTab(prefs: prefs)
                .tabItem { Label("BLE", systemImage: "antenna.radiowaves.left.and.right") }

            LogPrefsTab(prefs: prefs)
                .tabItem { Label("Logging", systemImage: "doc.text") }

            SimulatorPrefsTab(prefs: prefs)
                .tabItem { Label("Simulator", systemImage: "cpu") }

            AboutTab()
                .tabItem { Label("About", systemImage: "info.circle") }
        }
        .padding(20)
        .frame(width: 460, height: 320)
    }
}

// MARK: - BLE Prefs

struct BLEPrefsTab: View {
    @ObservedObject var prefs: AppPreferences

    var body: some View {
        Form {
            Section("Reconnection") {
                Stepper("Max reconnect attempts: \(prefs.maxReconnectAttempts)",
                        value: $prefs.maxReconnectAttempts, in: 1...20)

                HStack {
                    Text("Backoff cap (seconds):")
                    Spacer()
                    Slider(value: $prefs.reconnectBackoffCap, in: 5...120, step: 5)
                        .frame(width: 140)
                    Text("\(Int(prefs.reconnectBackoffCap))s")
                        .frame(width: 32)
                        .monospacedDigit()
                }

                Text("Reconnect delays: 1s → 2s → 4s → 8s … capped at \(Int(prefs.reconnectBackoffCap))s")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("Commands") {
                HStack {
                    Text("Command timeout:")
                    Spacer()
                    Slider(value: $prefs.commandTimeoutSeconds, in: 1...30, step: 0.5)
                        .frame(width: 140)
                    Text("\(String(format: "%.1f", prefs.commandTimeoutSeconds))s")
                        .frame(width: 36)
                        .monospacedDigit()
                }
                Text("Time before a queued BLE write is considered lost and the queue unblocks.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("MTU") {
                Picker("Target MTU", selection: $prefs.mtuTarget) {
                    Text("20 bytes (default)").tag(20)
                    Text("185 bytes (iOS opt.)").tag(185)
                    Text("512 bytes (max)").tag(512)
                }
                .pickerStyle(.segmented)
                Text("Actual MTU is negotiated with the peripheral — this is the requested value.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }
}

// MARK: - Log Prefs

struct LogPrefsTab: View {
    @ObservedObject var prefs: AppPreferences

    var body: some View {
        Form {
            Section("Display") {
                Toggle("Auto-scroll to latest entry", isOn: $prefs.logAutoScroll)
                Toggle("Show DEBUG level entries",    isOn: $prefs.logShowDebug)
            }

            Section("Buffer") {
                Picker("Maximum entries", selection: $prefs.logBufferSize) {
                    Text("500").tag(500)
                    Text("1,000").tag(1000)
                    Text("2,000").tag(2000)
                    Text("5,000").tag(5000)
                }
                .pickerStyle(.radioGroup)
                Text("Older entries are discarded when the buffer is full.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("Export") {
                Button("Export Full Log to Desktop…") {
                    exportLog()
                }
                .buttonStyle(.bordered)
            }
        }
        .formStyle(.grouped)
    }

    private func exportLog() {
        // Capture the log text on the main actor before opening the panel
        let text = BLELogger.shared.exportText()
        let panel = NSSavePanel()
        panel.nameFieldStringValue = "HatchBLE-\(Date().ISO8601Format()).log"
        panel.allowedContentTypes  = [.plainText]
        // panel.begin completion runs on the main thread but is not @MainActor
        // isolated — use Task @MainActor to safely call BLELogger.shared
        panel.begin { response in
            guard response == .OK, let url = panel.url else { return }
            try? text.write(to: url, atomically: true, encoding: .utf8)
            let filename = url.lastPathComponent
            Task { @MainActor in
                BLELogger.shared.info(.system, "Log exported to \(filename)")
            }
        }
    }
}

// MARK: - Simulator Prefs

struct SimulatorPrefsTab: View {
    @ObservedObject var prefs: AppPreferences

    var body: some View {
        Form {
            Section("Startup") {
                Toggle("Launch in simulator mode", isOn: $prefs.startInSimMode)
                Text("When enabled, the app starts with fake virtual devices already discovered — no Bluetooth hardware required.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("Simulated Devices") {
                LabeledContent("Device 1", value: "Hatch Rest+ (Nursery) — RSSI -52 dBm")
                LabeledContent("Device 2", value: "Hatch Baby (Master) — RSSI -68 dBm")
                LabeledContent("Device 3", value: "Hatch Restore 2 — RSSI -74 dBm")
            }

            Section("Timing") {
                Text("Discovery: devices appear 0.8s apart\nConnection handshake: ~950ms total\nState notify: every 1 second\nRSSI drift: ±3 dBm every 2 seconds\nWeak signal warning: after 45s")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }
}

// MARK: - About

struct AboutTab: View {
    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: "moon.fill")
                .font(.system(size: 44))
                .foregroundStyle(.blue)

            Text("HatchBLEGUI")
                .font(.title2)
                .fontWeight(.semibold)

            Text("Version 1.0")
                .foregroundStyle(.secondary)

            Text("A production BLE demo application demonstrating CoreBluetooth patterns for IoT-connected sleep devices.\n\nBuilt as a technical study reference for the Hatch Lead Mobile Engineer role.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 300)

            Text("Hawksnest Software · A5WW6PA8WT")
                .font(.caption2)
                .foregroundStyle(.tertiary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
