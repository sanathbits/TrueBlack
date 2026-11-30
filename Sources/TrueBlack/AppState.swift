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
        static let keepText = "keepTextBright"
    }

    /// Master switch from the menu bar. Turning it off restores everything but
    /// keeps the individual settings for next time.
    @Published var isEnabled: Bool {
        didSet { defaults.set(isEnabled, forKey: Keys.enabled); applyAll() }
    }
    @Published var crushEnabled: Bool {
        didSet { defaults.set(crushEnabled, forKey: Keys.crush); applyGamma() }
    }
    /// 0 = off, 1 = most aggressive.
    @Published var aggressiveness: Double {
        didSet { defaults.set(aggressiveness, forKey: Keys.strength); applyGamma() }
    }
    /// Lift mid/bright tones so text doesn't look dull at high aggressiveness.
    @Published var keepTextBright: Bool {
        didSet { defaults.set(keepTextBright, forKey: Keys.keepText); applyGamma() }
    }
    @Published var blackWallpaper: Bool {
        didSet { defaults.set(blackWallpaper, forKey: Keys.wallpaper); applyWallpaper() }
    }

    var threshold: Double { GammaController.threshold(forStrength: aggressiveness) }

    private let defaults = UserDefaults.standard
    private let gamma = GammaController()
    private let wallpaper = WallpaperController()
    private var refreshTimer: Timer?
    private var observers: [NSObjectProtocol] = []

    private init() {
        isEnabled = defaults.object(forKey: Keys.enabled) as? Bool ?? true
        crushEnabled = defaults.object(forKey: Keys.crush) as? Bool ?? true
        aggressiveness = defaults.object(forKey: Keys.strength) as? Double ?? 0.3
        keepTextBright = defaults.object(forKey: Keys.keepText) as? Bool ?? true
        blackWallpaper = defaults.object(forKey: Keys.wallpaper) as? Bool ?? false

        gamma.captureOriginals()
        observe()
        applyAll()
    }

    func shutdown() {
        refreshTimer?.invalidate()
        gamma.restore()
        wallpaper.restore()
    }

    // MARK: - Applying

    private var gammaActive: Bool { isEnabled && crushEnabled && aggressiveness > 0 }
    private var wallpaperActive: Bool { isEnabled && blackWallpaper }

    private func applyAll() {
        applyGamma()
        applyWallpaper()
    }

    private func applyGamma() {
        if gammaActive {
            gamma.apply(strength: aggressiveness, keepTextBright: keepTextBright)
            startRefreshTimer()
        } else {
            refreshTimer?.invalidate()
            refreshTimer = nil
            gamma.restore()
        }
    }

    private func applyWallpaper() {
        if wallpaperActive { wallpaper.applyBlack() } else { wallpaper.restore() }
    }

    /// Night Shift, True Tone, display sleep and other apps can reset gamma
    /// tables behind our back; re-assert ours every couple of seconds.
    private func startRefreshTimer() {
        guard refreshTimer == nil else { return }
        refreshTimer = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { _ in
            Task { @MainActor in
                let state = AppState.shared
                if state.gammaActive { state.gamma.apply(strength: state.aggressiveness, keepTextBright: state.keepTextBright) }
            }
        }
    }

    private func observe() {
        let center = NotificationCenter.default
        let workspace = NSWorkspace.shared.notificationCenter

        // Displays plugged in / unplugged / resolution changed.
        observers.append(center.addObserver(forName: NSApplication.didChangeScreenParametersNotification,
                                            object: nil, queue: .main) { _ in
            Task { @MainActor in
                let state = AppState.shared
                state.gamma.captureOriginals()
                state.applyAll()
            }
        })

        // Wake from sleep resets gamma.
        for name in [NSWorkspace.didWakeNotification, NSWorkspace.screensDidWakeNotification] {
            observers.append(workspace.addObserver(forName: name, object: nil, queue: .main) { _ in
                Task { @MainActor in AppState.shared.applyGamma() }
            })
        }

        // Wallpapers are per-Space, so (re)apply or restore when switching Spaces.
        observers.append(workspace.addObserver(forName: NSWorkspace.activeSpaceDidChangeNotification,
                                               object: nil, queue: .main) { _ in
            Task { @MainActor in AppState.shared.applyWallpaper() }
        })
    }
}
