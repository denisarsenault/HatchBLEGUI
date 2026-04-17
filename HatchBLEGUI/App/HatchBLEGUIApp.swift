import SwiftUI

@main
struct HatchBLEGUIApp: App {

    // Use SimulatorBLEManager so real BLE + simulator mode both work
    @StateObject private var bleManager = SimulatorBLEManager()
    private let prefs = AppPreferences.shared

    var body: some Scene {

        // ── Window 1: Devices + Controls ───────────────────────────────
        WindowGroup("Hatch BLE — Devices") {
            DevicesWindowView()
                .environmentObject(bleManager as HatchBLEManager)
                .environmentObject(BLELogger.shared)
                .environmentObject(bleManager.simulator)
                .onAppear {
                    if prefs.startInSimMode {
                        bleManager.simulator.start(driving: bleManager)
                    }
                }
        }
        .windowStyle(.titleBar)
        .windowToolbarStyle(.unified(showsTitle: true))
        .defaultSize(width: 980, height: 660)
        .commands {
            CommandGroup(after: .appInfo) {
                Button("Open Log Window") {}
                    .keyboardShortcut("l", modifiers: [.command, .shift])

                Divider()

                Button("Toggle Simulator") {
                    bleManager.toggleSimulator()
                }
                .keyboardShortcut("s", modifiers: [.command, .option])
            }
        }

        // ── Window 2: BLE Activity Log ──────────────────────────────────
        Window("BLE Activity Log", id: "log-window") {
            LogWindowView()
                .environmentObject(BLELogger.shared)
        }
        .windowStyle(.titleBar)
        .windowToolbarStyle(.unified(showsTitle: true))
        .defaultSize(width: 860, height: 520)

        // ── Window 3: Preferences ───────────────────────────────────────
        Settings {
            PreferencesView()
        }
    }
}
