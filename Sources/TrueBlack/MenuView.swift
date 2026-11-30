import SwiftUI

struct MenuView: View {
    @ObservedObject var state: AppState
    @ObservedObject var power: PowerMonitor
    @ObservedObject var rules: AppRules
    @ObservedObject var test: SavingsTest

    init(state: AppState) {
        self.state = state
        power = state.power
        rules = state.rules
        test = state.savingsTest
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            header
            PowerSummary(power: power)

            Divider()

            VStack(alignment: .leading, spacing: 12) {
                blackPointSection
                if state.perAppRules, let app = rules.frontApp {
                    AppRulePicker(rules: rules, app: app)
                }

                Divider()

                Toggle("Dim background windows", isOn: $state.dimBackground)
                if state.dimBackground {
                    LabeledSlider(title: "Darkness", value: $state.dimLevel, range: 0.3...1)
                        .padding(.leading, 20)
                }
                Toggle("Black wallpaper", isOn: $state.blackWallpaper)

                if state.displays.count > 1 {
                    Divider()
                    Text("Displays").font(.caption).foregroundStyle(.secondary)
                    ForEach(state.displays) { display in
                        DisplayToggle(state: state, display: display, showKind: false)
                    }
                }
            }
            .disabled(!state.isEnabled || test.isRunning)
            .opacity(state.isEnabled ? 1 : 0.5)

            if test.phase != .idle {
                Divider()
                SavingsTestView(test: test, compact: true)
            }

            Divider()

            HStack {
                Button("Settings…") { SettingsWindowController.shared.show() }
                    .keyboardShortcut(",")
                Spacer()
                if test.phase == .idle {
                    Button("Measure savings") { state.startSavingsTest() }
                }
                Button("Quit") { NSApp.terminate(nil) }
                    .keyboardShortcut("q")
            }
        }
        .padding(16)
        .frame(width: 320)
    }

    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("TrueBlack").font(.headline)
                Text(state.status)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer()
            Toggle("Enabled", isOn: $state.isEnabled)
                .toggleStyle(.switch)
                .labelsHidden()
                .disabled(test.isRunning)
        }
    }

    private var blackPointSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Toggle("Make near-black pure black", isOn: $state.crushEnabled)

            VStack(alignment: .leading, spacing: 6) {
                LabeledSlider(title: "Default strength", value: $state.aggressiveness, range: 0...1)

                // Live preview: the real display curve is applied to this
                // strip too, so its left part turns solid black.
                LinearGradient(colors: [.black, .white], startPoint: .leading, endPoint: .trailing)
                    .frame(height: 14)
                    .clipShape(RoundedRectangle(cornerRadius: 4))
                    .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(.quaternary))

                Text(state.effectiveStrength > 0
                     ? "Now: tones darker than \(Int((state.effectiveThreshold * 100).rounded()))% become pure black"
                     : "Now: not changing any colours")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(.leading, 20)
            .disabled(!state.crushEnabled)
            .opacity(state.crushEnabled ? 1 : 0.5)
        }
    }
}

// MARK: - Pieces shared with the Settings window

struct DisplayToggle: View {
    @ObservedObject var state: AppState
    let display: DisplayInfo
    let showKind: Bool

    var body: some View {
        Toggle(isOn: Binding(get: { state.isDisplayOn(display) },
                             set: { state.setDisplay(display, on: $0) })) {
            HStack(spacing: 8) {
                Image(systemName: display.isBuiltin ? "laptopcomputer" : "display")
                    .foregroundStyle(.secondary)
                    .frame(width: 18)
                VStack(alignment: .leading, spacing: 1) {
                    Text(display.name)
                    if showKind {
                        Text(display.isBuiltin ? "Built-in display" : "External display")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
    }
}

struct LabeledSlider: View {
    let title: String
    @Binding var value: Double
    let range: ClosedRange<Double>

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(title)
                Spacer()
                Text(AppState.percent(value))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }
            Slider(value: $value, in: range)
        }
    }
}

struct PowerSummary: View {
    @ObservedObject var power: PowerMonitor

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: power.onBattery ? "battery.75percent" : "powerplug")
                .foregroundStyle(.secondary)
            if let watts = power.watts {
                Text(String(format: "%.1f W", watts)).monospacedDigit().bold()
            } else {
                Text("— W")
            }
            Text(detail)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .font(.caption)
        .help("Whole-Mac power draw, averaged over the last minute by macOS.")
    }

    private var detail: String {
        var parts: [String] = []
        if let percent = power.batteryPercent { parts.append("\(percent)%") }
        parts.append(power.onBattery ? "on battery" : "plugged in")
        if power.lowPowerMode { parts.append("Low Power") }
        if !power.isAverage { parts.append("measuring…") }
        return "· " + parts.joined(separator: " · ")
    }
}

struct AppRulePicker: View {
    @ObservedObject var rules: AppRules
    let app: FrontApp

    var body: some View {
        HStack {
            AppIcon(bundleID: app.bundleID)
            Text(app.name).lineLimit(1)
            Spacer()
            Picker("Rule", selection: Binding(
                get: { rules.rule(for: app.bundleID)?.strength },
                set: { rules.setStrength($0, bundleID: app.bundleID, name: app.name) }
            )) {
                ForEach(AppRules.choices, id: \.label) { choice in
                    Text(choice.label).tag(choice.value)
                }
            }
            .labelsHidden()
            .frame(width: 100)
        }
        .padding(.leading, 20)
        .help("Rule used whenever \(app.name) is the active app")
    }
}

struct AppIcon: View {
    let bundleID: String

    var body: some View {
        Group {
            if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) {
                Image(nsImage: NSWorkspace.shared.icon(forFile: url.path))
                    .resizable()
            } else {
                Image(systemName: "app.dashed").resizable().foregroundStyle(.secondary)
            }
        }
        .frame(width: 18, height: 18)
    }
}

struct SavingsTestView: View {
    @ObservedObject var test: SavingsTest
    var compact = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            switch test.phase {
            case .idle:
                Text("Compares your Mac's real power draw with TrueBlack off and on, a minute at a time. Takes about 5 minutes.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Button("Measure battery savings") { AppState.shared.startSavingsTest() }

            case .syncing, .measuring:
                HStack {
                    Text("Measuring savings").bold()
                    Spacer()
                    Button("Cancel") { test.cancel() }
                }
                ProgressView(value: Double(test.completedSteps), total: Double(test.totalSteps))
                Text(stepText)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text("Keep the same windows on screen and don't change brightness until it finishes.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)

            case .done:
                results

            case .failed(let message):
                Text(message).font(.caption)
                Button("OK") { test.dismiss() }
            }
        }
    }

    private var stepText: String {
        switch test.phase {
        case .syncing: return "Waiting for the next macOS power reading…"
        case .measuring(let on):
            return "Step \(test.completedSteps + 1) of \(test.totalSteps): TrueBlack \(on ? "on" : "off") for about a minute"
        default: return ""
        }
    }

    @ViewBuilder private var results: some View {
        HStack {
            Text("Savings test result").bold()
            Spacer()
            Button("Done") { test.dismiss() }
        }
        if let off = test.offAverage, let on = test.onAverage,
           let saved = test.savedWatts, let percent = test.savedPercent, let extra = test.extraBatteryPercent {
            Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 4) {
                GridRow { Text("TrueBlack off"); Text(String(format: "%.2f W", off)).monospacedDigit() }
                GridRow { Text("TrueBlack on"); Text(String(format: "%.2f W", on)).monospacedDigit() }
            }
            .font(.callout)
            if saved > 0 {
                Text(String(format: "Saves %.2f W (%.0f%%) — about %.0f%% more battery time with this screen content.",
                            saved, percent, extra))
                    .font(.callout)
                    .foregroundStyle(.green)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Text("No measurable saving this time. Background activity may have changed during the test; try again with a mostly dark screen.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if !compact {
                Button("Run again") { AppState.shared.startSavingsTest() }
            }
        }
    }
}
