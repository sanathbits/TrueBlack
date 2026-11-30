import SwiftUI

@MainActor
final class SettingsWindowController {
    static let shared = SettingsWindowController()
    private var window: NSWindow?

    func show() {
        if window == nil {
            let hosting = NSHostingController(rootView: SettingsView(state: AppState.shared))
            let window = NSWindow(contentViewController: hosting)
            window.title = "TrueBlack Settings"
            window.styleMask = [.titled, .closable, .miniaturizable]
            window.isReleasedWhenClosed = false
            window.setContentSize(NSSize(width: 500, height: 640))
            window.center()
            self.window = window
        }
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }
}

struct SettingsView: View {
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
        Form {
            Section {
                ForEach(state.displays) { display in
                    DisplayToggle(state: state, display: display, showKind: true)
                }
            } header: {
                Text("Displays")
            } footer: {
                Text("TrueBlack only touches the displays switched on here: black point, wallpaper and dimming. External monitors start off — most aren't OLED, so there's little battery to save.")
            }

            Section {
                Toggle("Only run on battery power", isOn: $state.onlyOnBattery)
                Toggle("Boost when battery is low", isOn: $state.lowBatteryBoost)
                if state.lowBatteryBoost {
                    HStack {
                        Text("Low battery means below")
                        Spacer()
                        Text("\(Int(state.lowBatteryLevel))%").monospacedDigit().foregroundStyle(.secondary)
                    }
                    Slider(value: $state.lowBatteryLevel, in: 10...50, step: 5)
                }
                Toggle("Boost in Low Power Mode", isOn: $state.lowPowerBoost)
                if state.lowBatteryBoost || state.lowPowerBoost {
                    LabeledSlider(title: "Boost strength", value: $state.boostStrength, range: 0...1)
                }
            } header: {
                Text("Battery")
            } footer: {
                Text("Plugged in, TrueBlack can step aside entirely; on battery it works as normal, and switches to the boost strength when you need the battery to last. A boost only ever makes things stronger, and never overrides apps set to Off.")
            }

            Section {
                Toggle("Dim background windows", isOn: $state.dimBackground)
                LabeledSlider(title: "Darkness", value: $state.dimLevel, range: 0.3...1)
                    .disabled(!state.dimBackground)
            } header: {
                Text("Focus")
            } footer: {
                Text("Everything except the active window fades toward black. Clicks and taps still go through to the windows behind. At 100% background windows are fully black — the biggest OLED saving.")
            }

            Section {
                Toggle("Use per-app rules", isOn: $state.perAppRules)
                ForEach(rules.rules) { rule in
                    HStack {
                        AppIcon(bundleID: rule.bundleID)
                        Text(rule.name)
                        Spacer()
                        Picker(rule.name, selection: Binding(
                            get: { rules.rule(for: rule.bundleID)?.strength },
                            set: { rules.setStrength($0, bundleID: rule.bundleID, name: rule.name) }
                        )) {
                            ForEach(AppRules.choices, id: \.label) { choice in
                                Text(choice.label).tag(choice.value)
                            }
                        }
                        .labelsHidden()
                        .frame(width: 100)
                        Button {
                            rules.setStrength(nil, bundleID: rule.bundleID, name: rule.name)
                        } label: {
                            Image(systemName: "minus.circle")
                        }
                        .buttonStyle(.borderless)
                        .help("Remove rule")
                    }
                }
                .disabled(!state.perAppRules)
                HStack {
                    Menu("Add running app") {
                        ForEach(addableApps, id: \.bundleID) { app in
                            Button(app.name) { rules.setStrength(0, bundleID: app.bundleID, name: app.name) }
                        }
                    }
                    .fixedSize()
                    Spacer()
                    Button("Reset to defaults") { rules.resetToPresets() }
                }
                .disabled(!state.perAppRules)
            } header: {
                Text("Per-app rules")
            } footer: {
                Text("Applied whenever that app is active. Default uses the main strength slider. Browsers count as one app — TrueBlack can't tell a YouTube tab from any other tab.")
            }

            Section {
                SavingsTestView(test: test)
            } header: {
                Text("Battery savings test")
            }
        }
        .formStyle(.grouped)
        .frame(width: 500, height: 640)
    }

    private var addableApps: [FrontApp] {
        let me = ProcessInfo.processInfo.processIdentifier
        var seen = Set(rules.rules.map(\.bundleID))
        return NSWorkspace.shared.runningApplications
            .filter { $0.activationPolicy == .regular && $0.processIdentifier != me }
            .compactMap { app -> FrontApp? in
                guard let id = app.bundleIdentifier, seen.insert(id).inserted else { return nil }
                return FrontApp(bundleID: id, name: app.localizedName ?? id)
            }
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }
}
