# HatchBLEGUI

A production-grade macOS SwiftUI application demonstrating CoreBluetooth patterns
for IoT-connected sleep devices. **Fully functional without hardware** via the built-in
BLE Simulator.

---

## Quick Start

```bash
brew install xcodegen
cd HatchBLEGUI
xcodegen generate
open HatchBLEGUI.xcodeproj
```

Select **HatchBLEGUI** scheme → **My Mac** → ▶ Run.

The app launches in **Simulator mode** by default (configurable in Preferences → Simulator).
Three virtual Hatch devices appear automatically — no Bluetooth hardware required.

---

## Three Windows

### Window 1 — Devices (`⌘1`)

NavigationSplitView sidebar + tabbed detail. Toolbar: Scan/Stop, Disconnect, Simulator toggle,
Log window shortcut, SIM badge (orange when active).

**Sidebar:** Device list with animated RSSI signal bars, pulsing green connection dot,
signal quality label. Footer shows live connection state and device name.

**Detail pane — 5 tabs:**
- **Audio** — Play/Stop (withResponse, queued), Volume slider (withoutResponse, real-time)
- **Light** — RGB channel sliders, Brightness, live color swatch
- **Firmware** — .bin file picker, OTA progress with packet count stats, firmware version read
- **Wi-Fi** — SSID/password entry, live TLV hex payload preview, provisioning step indicator
- **State** — Raw DeviceStatePayload values from notify characteristic + connection info

### Window 2 — BLE Activity Log (`⌘⇧L`)

Every BLE event timestamped to milliseconds. Filter by Level (Debug/Info/Warn/Error) and
Category (BLE/QUEUE/OTA/WIFI/SYS). Full-text search. Auto-scroll toggle. One-click Copy
(filtered view to clipboard). Export full log to file via Preferences. Error rows red-tinted,
warning rows amber. Text selection on individual rows.

### Window 3 — Preferences (`⌘,`)

- **BLE**: Max reconnect attempts, backoff cap, command timeout, target MTU
- **Logging**: Auto-scroll, debug visibility, buffer size (500–5000), Export to file
- **Simulator**: Launch-in-sim toggle, timing documentation for all fake events
- **About**: App info

---

## Simulator Mode

Click the **SIM ●** badge in the toolbar (orange when active) to open the
**Simulator Control Panel** popover:

- Live list of 3 virtual devices with real-time RSSI drift values
- Connected device's live state readout (volume, brightness, RGB color swatch, playing)
- **Inject Events**: Drop & Reconnect (exercises exponential backoff), Weak Signal Warning,
  State Notify Burst (5 rapid updates), Log Noise (50 mixed-level entries)
- **Deactivate** button to switch back to real CoreBluetooth

Toggle simulator: `⌘⌥S` or the CPU toolbar button.

The simulator drives the complete state machine: scan → discover → connect →
MTU negotiation → service discovery → characteristic discovery → ready → state notify ticks.
All at realistic timing so the log window fills with authentic-looking traffic.

---

## Keyboard Shortcuts

| Shortcut | Action |
|---|---|
| `⌘⇧L`   | Open Log window |
| `⌘⌥S`   | Toggle Simulator on/off |
| `⌘,`    | Preferences |

---

## Project Structure

```
HatchBLEGUI/
├── project.yml
└── HatchBLEGUI/
    ├── App/
    │   ├── HatchBLEGUIApp.swift          @main — 3 Window scenes, sim auto-start
    │   ├── Info.plist
    │   └── HatchBLEGUI.entitlements
    ├── Assets.xcassets/
    ├── Logging/
    │   ├── LogEntry.swift
    │   └── BLELogger.swift               @MainActor singleton, 2000-entry buffer, filter, export
    ├── BLE/
    │   ├── ConnectionState.swift         State machine enum + BLEError
    │   ├── HatchBLEManager.swift         CBCentralManager + full delegate chain + logging
    │   ├── CommandQueue.swift            Serial write queue + async/await
    │   ├── OTAUpdateManager.swift        Chunked OTA, CRC32, resume-from-offset
    │   └── WifiProvisioningManager.swift TLV credential delivery
    ├── Simulator/
    │   ├── SimulatedDevice.swift         Virtual peripheral with RSSI drift + state
    │   ├── MockCBPeripheral.swift        Safe CBPeripheral stub (no-op overrides)
    │   ├── SimulatorEngine.swift         Full event simulation — scan/connect/OTA/wifi/drops
    │   └── SimulatorBLEManager.swift     HatchBLEManager subclass intercepting all commands
    ├── Models/
    │   └── HatchDevice.swift
    └── Views/
        ├── DevicesWindowView.swift
        ├── DeviceListSidebarView.swift
        ├── DeviceDetailView.swift
        ├── LogWindowView.swift
        ├── SimulatorControlView.swift    SIM badge + Control Panel popover
        └── Preferences/
            └── PreferencesView.swift     4-tab Settings scene
```

---

## Architecture Notes

**SimulatorBLEManager** is a subclass of **HatchBLEManager** — not a protocol/mock swap.
This means the real BLE path is always one `super.call()` away. Toggling simulator
on and off at runtime requires no view changes, no environment swapping.

**BLELogger.shared** is injected as `@EnvironmentObject` into both windows from the
same instance, so the log window updates in real time with zero bridging.

**ConnectionState** is a proper enum — not booleans — so the SwiftUI views can pattern-match
on `.ready(peripheral)` to extract the peripheral directly without optional-chaining hell.
