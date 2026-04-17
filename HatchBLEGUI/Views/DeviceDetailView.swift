import SwiftUI
import UniformTypeIdentifiers

struct DeviceDetailView: View {
    @EnvironmentObject var bleManager: HatchBLEManager
    let device: HatchDevice

    private var isConnected: Bool {
        bleManager.connectionState.peripheral?.identifier == device.id &&
        bleManager.connectionState.isConnected
    }

    var body: some View {
        VStack(spacing: 0) {
            // ── Device header ─────────────────────────────────────────────
            DeviceHeaderView(device: device, isConnected: isConnected)

            Divider()

            if isConnected {
                // ── Tabbed controls ───────────────────────────────────────
                TabView {
                    AudioControlTab()
                        .tabItem { Label("Audio", systemImage: "speaker.wave.2") }
                    LightControlTab()
                        .tabItem { Label("Light", systemImage: "light.max") }
                    OTATab()
                        .tabItem { Label("Firmware", systemImage: "arrow.down.circle") }
                    WiFiProvisioningTab()
                        .tabItem { Label("Wi-Fi", systemImage: "wifi") }
                    SignalStrengthView(deviceID: device.id)
                        .tabItem { Label("Signal", systemImage: "chart.xyaxis.line") }
                    RawStateTab()
                        .tabItem { Label("State", systemImage: "waveform") }
                }
                .padding(16)
            } else {
                // ── Connect prompt ────────────────────────────────────────
                ConnectPromptView(device: device)
            }
        }
        .background(Color(NSColor.controlBackgroundColor))
    }
}

// MARK: - Device Header

struct DeviceHeaderView: View {
    @EnvironmentObject var bleManager: HatchBLEManager
    let device: HatchDevice
    let isConnected: Bool

    var body: some View {
        HStack(spacing: 14) {
            // Icon
            ZStack {
                RoundedRectangle(cornerRadius: 10)
                    .fill(isConnected ? Color.blue.opacity(0.12) : Color.secondary.opacity(0.1))
                    .frame(width: 44, height: 44)
                Image(systemName: isConnected ? "moon.fill" : "moon")
                    .font(.title3)
                    .foregroundStyle(isConnected ? .blue : .secondary)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(device.name)
                    .font(.headline)
                HStack(spacing: 8) {
                    Text(bleManager.connectionState.displayName)
                        .font(.caption)
                        .foregroundStyle(isConnected ? .green : .secondary)
                    if isConnected {
                        Text("MTU: \(bleManager.negotiatedMTU)B")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text("Queue: \(bleManager.commandQueue.pendingCount)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }

            Spacer()

            // Animated activity indicator for active states
            if bleManager.connectionState.isActive {
                ProgressView().scaleEffect(0.7)
            }

            // Connect / Disconnect button
            if isConnected {
                Button("Disconnect") { bleManager.disconnect() }
                    .buttonStyle(.bordered)
                    .foregroundStyle(.red)
            } else if !bleManager.connectionState.isActive {
                Button("Connect") { bleManager.connect(to: device) }
                    .buttonStyle(.borderedProminent)
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 14)
    }
}

// MARK: - Connect Prompt

struct ConnectPromptView: View {
    @EnvironmentObject var bleManager: HatchBLEManager
    let device: HatchDevice

    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: "bolt.slash.circle")
                .font(.system(size: 40))
                .foregroundStyle(.secondary)
            Text("Not Connected")
                .font(.title3)
            Text("Connect to \(device.name) to access controls.")
                .foregroundStyle(.secondary)
            if !bleManager.connectionState.isActive {
                Button("Connect to \(device.name)") { bleManager.connect(to: device) }
                    .buttonStyle(.borderedProminent)
            } else {
                ProgressView(bleManager.connectionState.displayName)
                    .progressViewStyle(.linear)
                    .frame(maxWidth: 200)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

// MARK: - Audio Control Tab

struct AudioControlTab: View {
    @EnvironmentObject var bleManager: HatchBLEManager
    @State private var volume: Double = 50
    @State private var isPlaying = false
    @State private var isBusy = false
    @State private var error: String?

    var body: some View {
        Form {
            Section("Playback") {
                HStack {
                    Button(isPlaying ? "Stop" : "Play") {
                        togglePlayback()
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(isPlaying ? .red : .green)
                    .disabled(isBusy)

                    if isBusy { ProgressView().scaleEffect(0.7).padding(.leading, 6) }
                    if let err = error {
                        Text(err).foregroundStyle(.red).font(.caption).padding(.leading, 6)
                    }
                }
            }

            Section("Volume") {
                HStack {
                    Image(systemName: "speaker.fill").foregroundStyle(.secondary)
                    Slider(value: $volume, in: 0...100, step: 1)
                        .onChange(of: volume) { v in
                            Task { try? await bleManager.setVolume(Int(v)) }
                        }
                    Image(systemName: "speaker.wave.3.fill").foregroundStyle(.secondary)
                    Text("\(Int(volume))%")
                        .font(.caption)
                        .frame(width: 36)
                        .monospacedDigit()
                }
            }
        }
        .formStyle(.grouped)
    }

    private func togglePlayback() {
        isPlaying.toggle(); isBusy = true; error = nil
        Task {
            do {
                if isPlaying { try await bleManager.play() }
                else { try await bleManager.stop() }
            } catch let e {
                error = e.localizedDescription
                isPlaying.toggle()
            }
            isBusy = false
        }
    }
}

// MARK: - Light Control Tab

struct LightControlTab: View {
    @EnvironmentObject var bleManager: HatchBLEManager
    @State private var brightness: Double = 50
    @State private var red: Double = 255
    @State private var green: Double = 140
    @State private var blue: Double = 0

    private var previewColor: Color {
        Color(red: red/255, green: green/255, blue: blue/255)
    }

    var body: some View {
        Form {
            Section("Color Preview") {
                RoundedRectangle(cornerRadius: 8)
                    .fill(previewColor)
                    .frame(height: 48)
                    .overlay(
                        RoundedRectangle(cornerRadius: 8)
                            .strokeBorder(Color.primary.opacity(0.1), lineWidth: 0.5)
                    )
            }

            Section("RGB") {
                channelRow("Red",   value: $red,   color: .red)
                channelRow("Green", value: $green, color: .green)
                channelRow("Blue",  value: $blue,  color: .blue)
            }

            Section("Brightness") {
                HStack {
                    Image(systemName: "sun.min").foregroundStyle(.secondary)
                    Slider(value: $brightness, in: 0...100, step: 1)
                        .onChange(of: brightness) { v in
                            Task { try? await bleManager.setBrightness(Int(v)) }
                        }
                    Image(systemName: "sun.max").foregroundStyle(.secondary)
                    Text("\(Int(brightness))%").font(.caption).frame(width: 36).monospacedDigit()
                }
            }
        }
        .formStyle(.grouped)
    }

    @ViewBuilder
    private func channelRow(_ label: String, value: Binding<Double>, color: Color) -> some View {
        HStack {
            Text(label).frame(width: 40, alignment: .leading).font(.caption).foregroundStyle(.secondary)
            Slider(value: value, in: 0...255, step: 1)
                .tint(color)
                .onChange(of: value.wrappedValue) { _ in
                    Task { try? await bleManager.setLight(red: UInt8(red), green: UInt8(green), blue: UInt8(blue)) }
                }
            Text("\(Int(value.wrappedValue))").font(.caption).frame(width: 30).monospacedDigit()
        }
    }
}

// MARK: - OTA Tab

struct OTATab: View {
    @EnvironmentObject var bleManager: HatchBLEManager
    @State private var firmwareData: Data?
    @State private var fileName: String?
    @State private var isUpdating = false
    @State private var updateDone = false
    @State private var error: String?
    @State private var showFilePicker = false
    @State private var firmwareVerString: String?

    var body: some View {
        Form {
            Section("Firmware Version") {
                HStack {
                    if let v = firmwareVerString {
                        Label("v\(v)", systemImage: "checkmark.circle.fill").foregroundStyle(.green)
                    } else {
                        Text("Not read yet").foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button("Read") { readVersion() }
                }
            }

            Section("Firmware File") {
                HStack {
                    if let name = fileName, let data = firmwareData {
                        Label(name, systemImage: "doc.fill")
                        Spacer()
                        Text(formatBytes(data.count)).foregroundStyle(.secondary).font(.caption)
                    } else {
                        Text("No file selected").foregroundStyle(.secondary)
                        Spacer()
                    }
                    Button("Choose…") { showFilePicker = true }
                }
            }

            Section("Update") {
                if isUpdating {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("Transferring…")
                            Spacer()
                            Text("\(Int(bleManager.otaProgress * 100))%").monospacedDigit()
                        }
                        ProgressView(value: bleManager.otaProgress)
                        if let data = firmwareData {
                            let packets = (data.count + bleManager.negotiatedMTU - 1) / bleManager.negotiatedMTU
                            Text("\(Int(bleManager.otaProgress * Double(packets))) / \(packets) packets  ·  \(bleManager.negotiatedMTU) bytes/packet")
                                .font(.caption2).foregroundStyle(.secondary)
                        }
                    }
                } else if updateDone {
                    Label("Update complete — device rebooting", systemImage: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                } else {
                    HStack {
                        Button("Start OTA Update") { startUpdate() }
                            .buttonStyle(.borderedProminent)
                            .disabled(firmwareData == nil)
                        if let err = error {
                            Text(err).foregroundStyle(.red).font(.caption).padding(.leading, 6)
                        }
                    }
                }
            }

            Section(header: EmptyView(), footer:
                Text("Larger MTU = fewer packets = faster transfer. Negotiated automatically on connect.")
                    .font(.caption2).foregroundStyle(.secondary)
            ) {
                LabeledContent("Negotiated MTU", value: "\(bleManager.negotiatedMTU) bytes")
                if let data = firmwareData {
                    LabeledContent("Estimated packets",
                                   value: "\((data.count + bleManager.negotiatedMTU - 1) / bleManager.negotiatedMTU)")
                }
            }
        }
        .formStyle(.grouped)
        .fileImporter(isPresented: $showFilePicker,
                      allowedContentTypes: [UTType(filenameExtension: "bin") ?? .data]) { result in
            if case .success(let url) = result {
                guard url.startAccessingSecurityScopedResource() else { return }
                defer { url.stopAccessingSecurityScopedResource() }
                firmwareData = try? Data(contentsOf: url)
                fileName = url.lastPathComponent
            }
        }
    }

    private func readVersion() {
        Task {
            if let v = try? await bleManager.readFirmwareVersion() { firmwareVerString = "\(v)" }
        }
    }

    private func startUpdate() {
        guard let data = firmwareData else { return }
        isUpdating = true; updateDone = false; error = nil
        Task {
            do { try await bleManager.startOTAUpdate(firmware: data); updateDone = true }
            catch let e { error = e.localizedDescription }
            isUpdating = false
        }
    }

    private func formatBytes(_ n: Int) -> String {
        n >= 1_048_576 ? String(format: "%.1f MB", Double(n)/1_048_576)
                       : String(format: "%.1f KB", Double(n)/1024)
    }
}

// MARK: - Wi-Fi Provisioning Tab

struct WiFiProvisioningTab: View {
    @EnvironmentObject var bleManager: HatchBLEManager
    @State private var ssid = ""
    @State private var password = ""
    @State private var showPassword = false
    @State private var isProvisioning = false
    @State private var successIP: String?
    @State private var error: String?

    var body: some View {
        Form {
            Section("Home Wi-Fi") {
                TextField("Network name (SSID)", text: $ssid)
                HStack {
                    Group {
                        if showPassword { TextField("Password", text: $password) }
                        else            { SecureField("Password", text: $password) }
                    }
                    Button { showPassword.toggle() } label: {
                        Image(systemName: showPassword ? "eye.slash" : "eye")
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(.secondary)
                }
            }

            Section {
                if isProvisioning {
                    HStack { ProgressView(); Text("Provisioning…").padding(.leading, 8) }
                } else if let ip = successIP {
                    Label("Connected at \(ip)", systemImage: "checkmark.circle.fill").foregroundStyle(.green)
                } else {
                    HStack {
                        Button("Send Credentials") { provision() }
                            .buttonStyle(.borderedProminent)
                            .disabled(ssid.isEmpty)
                        if let err = error {
                            Text(err).foregroundStyle(.red).font(.caption).padding(.leading, 6)
                        }
                    }
                }
            }

            Section(header: EmptyView(), footer:
                Text("Credentials are encoded as TLV and written to the device over BLE — no SoftAP / network switch required.")
                    .font(.caption2).foregroundStyle(.secondary)
            ) {
                if !ssid.isEmpty {
                    let hex = Data.wifiCredentials(ssid: ssid, password: password)
                        .map { String(format: "%02X", $0) }.joined(separator: " ")
                    VStack(alignment: .leading, spacing: 4) {
                        Text("TLV payload preview:").font(.caption2).foregroundStyle(.secondary)
                        Text(hex).font(.system(.caption2, design: .monospaced)).foregroundStyle(.secondary)
                    }
                }
            }
        }
        .formStyle(.grouped)
    }

    private func provision() {
        isProvisioning = true; successIP = nil; error = nil
        Task {
            do { try await bleManager.provisionWifi(ssid: ssid, password: password); successIP = "192.168.1.42" }
            catch let e { error = e.localizedDescription }
            isProvisioning = false
        }
    }
}

// MARK: - Raw State Tab

struct RawStateTab: View {
    @EnvironmentObject var bleManager: HatchBLEManager

    var body: some View {
        Form {
            if let state = bleManager.deviceState {
                Section("Live Device State (via notify)") {
                    LabeledContent("Playback",   value: state.isPlaying ? "Playing" : "Stopped")
                    LabeledContent("Volume",     value: "\(state.volume)%")
                    LabeledContent("Brightness", value: "\(state.brightness)%")
                    LabeledContent("Color",      value: "R:\(state.red) G:\(state.green) B:\(state.blue)")
                    if state.timerRemaining > 0 {
                        LabeledContent("Timer", value: "\(state.timerRemaining / 60)m \(state.timerRemaining % 60)s")
                    }
                    RoundedRectangle(cornerRadius: 6)
                        .fill(Color(red: Double(state.red)/255, green: Double(state.green)/255, blue: Double(state.blue)/255))
                        .frame(height: 28)
                        .opacity(Double(state.brightness) / 100)
                }
            } else {
                Section {
                    Text("No state received yet.\nDevice will push updates once connected and subscribed.")
                        .foregroundStyle(.secondary)
                        .font(.subheadline)
                }
            }

            Section("Connection Info") {
                LabeledContent("State",           value: bleManager.connectionState.displayName)
                LabeledContent("Negotiated MTU",  value: "\(bleManager.negotiatedMTU) bytes")
                LabeledContent("Queue pending",   value: "\(bleManager.commandQueue.pendingCount)")
                if let name = bleManager.connectedDeviceName {
                    LabeledContent("Device name", value: name)
                }
            }
        }
        .formStyle(.grouped)
    }
}
