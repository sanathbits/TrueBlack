import AppKit
import Combine

@MainActor
final class AppState: ObservableObject {
    static let shared = AppState()

    private enum Keys {
        static let enabled = "enabled"
        static let crush = "crushEnabled"
        static let strength = "aggressiveness"
        static let wallpaper = "blackWallpaper"
        static let onlyOnBattery = "onlyOnBattery"
        static let lowBatteryBoost = "lowBatteryBoost"
        static let lowBatteryLevel = "lowBatteryLevel"
        static let lowPowerBoost = "lowPowerBoost"
        static let boostStrength = "boostStrength"
        static let dim = "dimBackground"
        static let dimLevel = "dimLevel"
        static let perApp = "perAppRules"
        static let displays = "displayEnabled"
    }

    // MARK: - Settings

    /// Master switch from the menu bar. Turning it off restores everything but
    /// keeps the individual settings for next time.
    @Published var isEnabled: Bool { didSet { save(isEnabled, Keys.enabled); evaluate() } }
    @Published var crushEnabled: Bool { didSet { save(crushEnabled, Keys.crush); evaluate() } }
    /// Default strength: 0 = off, 1 = most aggressive.
    @Published var aggressiveness: Double { didSet { save(aggressiveness, Keys.strength); evaluate(animated: false) } }
    @Published var blackWallpaper: Bool { didSet { save(blackWallpaper, Keys.wallpaper); evaluate() } }

    /// Battery-aware: only run while unplugged.
    @Published var onlyOnBattery: Bool { didSet { save(onlyOnBattery, Keys.onlyOnBattery); evaluate() } }
    /// Battery-aware: switch to `boostStrength` below `lowBatteryLevel` percent.
    @Published var lowBatteryBoost: Bool { didSet { save(lowBatteryBoost, Keys.lowBatteryBoost); evaluate() } }
    @Published var lowBatteryLevel: Double { didSet { save(lowBatteryLevel, Keys.lowBatteryLevel); evaluate() } }
    /// Battery-aware: switch to `boostStrength` while Low Power Mode is on.
    @Published var lowPowerBoost: Bool { didSet { save(lowPowerBoost, Keys.lowPowerBoost); evaluate() } }
    /// Strength used while a boost applies (never lowers a stronger setting).
    @Published var boostStrength: Double { didSet { save(boostStrength, Keys.boostStrength); evaluate(animated: false) } }

    @Published var dimBackground: Bool { didSet { save(dimBackground, Keys.dim); evaluate() } }
    /// 0...1, how dark background windows get.
    @Published var dimLevel: Double { didSet { save(dimLevel, Keys.dimLevel); dimmer.opacity = dimLevel } }

    @Published var perAppRules: Bool { didSet { save(perAppRules, Keys.perApp); evaluate() } }

    /// Per-display on/off, keyed by display UUID. Displays not listed use
    /// `defaultOn(_:)`.
    @Published private var displayEnabled: [String: Bool] {
        didSet { save(displayEnabled, Keys.displays); displaysChanged() }
    }

    // MARK: - Live state

    /// Connected displays, refreshed when screens are plugged in or removed.
    @Published private(set) var displays: [DisplayInfo] = Displays.connected()

    /// Strength actually applied right now, after battery and app rules.
    @Published private(set) var effectiveStrength: Double = 0
    /// Short explanation of why, for the menu.
    @Published private(set) var status = ""

    var effectiveThreshold: Double { GammaController.threshold(forStrength: effectiveStrength) }

    let power = PowerMonitor()
    let rules = AppRules()
    let savingsTest = SavingsTest()

    private let defaults = UserDefaults.standard
    private let gamma = GammaController()
    private let wallpaper = WallpaperController()
    private let dimmer = FocusDimmer()

    private var testOverride: Bool?
    private var wallpaperActive: Bool?
    private var currentStrength = 0.0
    private var animation: (timer: Timer, start: Double, target: Double, step: Int)?
    private var refreshTimer: Timer?
    private var observers: [NSObjectProtocol] = []

    private init() {
        let stored = UserDefaults.standard
        func bool(_ key: String, _ fallback: Bool) -> Bool { stored.object(forKey: key) as? Bool ?? fallback }
        func double(_ key: String, _ fallback: Double) -> Double { stored.object(forKey: key) as? Double ?? fallback }

        isEnabled = bool(Keys.enabled, true)
        crushEnabled = bool(Keys.crush, true)
        aggressiveness = double(Keys.strength, 0.75)
        blackWallpaper = bool(Keys.wallpaper, false)
        onlyOnBattery = bool(Keys.onlyOnBattery, false)
        lowBatteryBoost = bool(Keys.lowBatteryBoost, true)
        lowBatteryLevel = double(Keys.lowBatteryLevel, 30)
        lowPowerBoost = bool(Keys.lowPowerBoost, true)
        boostStrength = double(Keys.boostStrength, 0.75)
        dimBackground = bool(Keys.dim, false)
        dimLevel = double(Keys.dimLevel, 0.85)
        perAppRules = bool(Keys.perApp, true)
        displayEnabled = stored.dictionary(forKey: Keys.displays) as? [String: Bool] ?? [:]

        gamma.captureOriginals()
        dimmer.opacity = dimLevel
        dimmer.displays = activeDisplayIDs

        power.onPowerStateChange = { [weak self] in self?.evaluate() }
        power.onReading = { [weak self] reading in self?.savingsTest.handle(reading) }
        rules.onChange = { [weak self] in self?.evaluate() }
        savingsTest.setOverride = { [weak self] value in
            guard let self else { return }
            self.testOverride = value
            self.power.setFastPolling(value != nil)
            self.evaluate(animated: false)
        }

        observe()
        evaluate(animated: false)
    }

    func shutdown() {
        refreshTimer?.invalidate()
        animation?.timer.invalidate()
        dimmer.setActive(false)
        gamma.restore()
        wallpaper.restore()
    }

    func startSavingsTest() {
        savingsTest.start(supported: power.supportsTelemetry)
    }

    // MARK: - Displays

    /// The built-in (OLED) screen is on by default; external monitors are off,
    /// since most aren't OLED. On a Mac with no built-in screen connected,
    /// everything defaults to on.
    private func defaultOn(_ display: DisplayInfo) -> Bool {
        display.isBuiltin || !displays.contains(where: \.isBuiltin)
    }

    func isDisplayOn(_ display: DisplayInfo) -> Bool {
        displayEnabled[display.uuid] ?? defaultOn(display)
    }

    func setDisplay(_ display: DisplayInfo, on: Bool) {
        displayEnabled[display.uuid] = on
    }

    func isDisplayOn(screen: NSScreen) -> Bool {
        guard let id = Displays.displayID(screen) else { return false }
        return displays.first { $0.id == id }.map(isDisplayOn) ?? false
    }

    var activeDisplayIDs: Set<CGDirectDisplayID> {
        Set(displays.filter(isDisplayOn).map(\.id))
    }

    private func displaysChanged() {
        dimmer.displays = activeDisplayIDs
        applyCurrentGamma()
        applyWallpaper()
        evaluate(animated: false)
    }

    // MARK: - Deciding what to apply

    func evaluate(animated: Bool = true) {
        let rule = perAppRules ? rules.rule(for: rules.frontApp?.bundleID) : nil
        let batteryGate = !onlyOnBattery || power.onBattery
        var target = 0.0
        var dim = false
        var text: String

        if let forced = testOverride {
            // Savings test: everything off vs. your normal settings switched on.
            if forced {
                let ruled = rule.map { $0.strength > 0 ? $0.strength : aggressiveness } ?? aggressiveness
                target = crushEnabled ? ruled : 0
                dim = dimBackground
                text = "Savings test · TrueBlack on"
            } else {
                text = "Savings test · TrueBlack off"
            }
        } else if !isEnabled {
            text = "Paused"
        } else if !batteryGate {
            text = "Waiting for battery power"
        } else if activeDisplayIDs.isEmpty {
            text = "Off on every display"
        } else {
            dim = dimBackground
            if !crushEnabled {
                text = dim ? "Dimming background windows" : "Black point off"
            } else if let rule, rule.strength == 0 {
                text = "Off for \(rule.name)"
            } else {
                target = rule?.strength ?? aggressiveness
                text = rule.map { "\(Self.percent(target)) · rule for \($0.name)" } ?? "\(Self.percent(target)) · default"
                if power.onBattery, lowBatteryBoost, let level = power.batteryPercent, Double(level) <= lowBatteryLevel,
                   boostStrength > target {
                    target = boostStrength
                    text = "\(Self.percent(target)) · low battery boost"
                } else if lowPowerBoost, power.lowPowerMode, boostStrength > target {
                    target = boostStrength
                    text = "\(Self.percent(target)) · Low Power Mode boost"
                }
            }
        }

        if text != status || target != effectiveStrength {
            log.info("state: \(text, privacy: .public) strength=\(target) dim=\(dim)")
        }
        effectiveStrength = target
        status = text
        dimmer.setActive(dim)
        setGamma(target, animated: animated)

        let wantWallpaper = isEnabled && blackWallpaper && batteryGate
        if wantWallpaper != wallpaperActive {
            wallpaperActive = wantWallpaper
            applyWallpaper()
        }
    }

    static func percent(_ value: Double) -> String { "\(Int((value * 100).rounded()))%" }

    // MARK: - Gamma (with a short fade between strengths)

    private func setGamma(_ target: Double, animated: Bool) {
        animation?.timer.invalidate()
        animation = nil
        if target > 0 { startRefreshTimer() } else { stopRefreshTimer() }

        guard animated, abs(target - currentStrength) > 0.01 else {
            currentStrength = target
            applyCurrentGamma()
            return
        }
        let timer = Timer.scheduledTimer(withTimeInterval: 1.0 / 60, repeats: true) { _ in
            MainActor.assumeIsolated { AppState.shared.stepAnimation() }
        }
        animation = (timer, currentStrength, target, 0)
    }

    private func stepAnimation() {
        guard var anim = animation else { return }
        let steps = 15 // ~0.25 s
        anim.step += 1
        let p = Double(anim.step) / Double(steps)
        let eased = p * p * (3 - 2 * p)
        currentStrength = anim.start + (anim.target - anim.start) * eased
        applyCurrentGamma()
        if anim.step >= steps {
            anim.timer.invalidate()
            animation = nil
        } else {
            animation = anim
        }
    }

    private func applyCurrentGamma() {
        if currentStrength > 0.001 {
            gamma.apply(strength: currentStrength, displays: activeDisplayIDs)
        } else {
            gamma.restore()
        }
    }

    /// Night Shift, True Tone, display sleep and other apps can reset gamma
    /// tables behind our back; re-assert ours every couple of seconds.
    private func startRefreshTimer() {
        guard refreshTimer == nil else { return }
        refreshTimer = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { _ in
            MainActor.assumeIsolated {
                let state = AppState.shared
                if state.animation == nil, state.currentStrength > 0.001 { state.applyCurrentGamma() }
            }
        }
    }

    private func stopRefreshTimer() {
        refreshTimer?.invalidate()
        refreshTimer = nil
    }

    private func applyWallpaper() {
        let active = wallpaperActive == true
        wallpaper.update { active && isDisplayOn(screen: $0) }
    }

    private func save(_ value: Any, _ key: String) {
        defaults.set(value, forKey: key)
    }

    private func observe() {
        let center = NotificationCenter.default
        let workspace = NSWorkspace.shared.notificationCenter

        // Displays plugged in / unplugged / resolution changed.
        observers.append(center.addObserver(forName: NSApplication.didChangeScreenParametersNotification,
                                            object: nil, queue: .main) { _ in
            MainActor.assumeIsolated {
                let state = AppState.shared
                state.displays = Displays.connected()
                state.gamma.captureOriginals()
                state.displaysChanged()
            }
        })

        // Wake from sleep resets gamma.
        for name in [NSWorkspace.didWakeNotification, NSWorkspace.screensDidWakeNotification] {
            observers.append(workspace.addObserver(forName: name, object: nil, queue: .main) { _ in
                MainActor.assumeIsolated { AppState.shared.applyCurrentGamma() }
            })
        }

        // Wallpapers are per-Space, so (re)apply or restore when switching Spaces.
        observers.append(workspace.addObserver(forName: NSWorkspace.activeSpaceDidChangeNotification,
                                               object: nil, queue: .main) { _ in
            MainActor.assumeIsolated { AppState.shared.applyWallpaper() }
        })
    }
}
