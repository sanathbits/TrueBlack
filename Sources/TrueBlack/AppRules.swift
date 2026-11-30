import AppKit

/// A per-app override of the black-point strength. `strength == 0` means
/// TrueBlack is off while that app is in front.
struct AppRule: Identifiable, Codable, Equatable {
    var bundleID: String
    var name: String
    var strength: Double
    var id: String { bundleID }
}

struct FrontApp: Equatable {
    var bundleID: String
    var name: String
}

/// Stores per-app rules and tracks which app is in front.
@MainActor
final class AppRules: ObservableObject {
    /// Strength choices offered in the UI (nil = use the default slider).
    static let choices: [(label: String, value: Double?)] = [
        ("Default", nil), ("Off", 0), ("25%", 0.25), ("50%", 0.5), ("75%", 0.75), ("100%", 1),
    ]

    @Published private(set) var rules: [AppRule] = []
    @Published private(set) var frontApp: FrontApp?

    /// Called whenever the front app or a rule changes.
    var onChange: (() -> Void)?

    private let defaults = UserDefaults.standard
    private let rulesKey = "appRules"
    private let seededKey = "appRulesSeeded"
    private var observer: NSObjectProtocol?

    init() {
        load()
        if !defaults.bool(forKey: seededKey) {
            rules = Self.presets
            save()
            defaults.set(true, forKey: seededKey)
        }
        updateFrontApp(NSWorkspace.shared.frontmostApplication)
        observer = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main
        ) { note in
            let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
            MainActor.assumeIsolated { AppRules.sharedRef?.updateFrontApp(app) }
        }
        AppRules.sharedRef = self
    }

    // Weak back-reference so the notification closure doesn't capture self.
    private static weak var sharedRef: AppRules?

    func rule(for bundleID: String?) -> AppRule? {
        guard let bundleID else { return nil }
        return rules.first { $0.bundleID == bundleID }
    }

    /// Sets (or with nil, removes) the rule for an app.
    func setStrength(_ strength: Double?, bundleID: String, name: String) {
        rules.removeAll { $0.bundleID == bundleID }
        if let strength {
            rules.append(AppRule(bundleID: bundleID, name: name, strength: strength))
        }
        rules.sort { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        save()
        onChange?()
    }

    func resetToPresets() {
        rules = Self.presets
        save()
        onChange?()
    }

    static func label(for strength: Double?) -> String {
        choices.first { $0.value == strength }?.label ?? "\(Int(((strength ?? 0) * 100).rounded()))%"
    }

    // MARK: - Private

    private func updateFrontApp(_ app: NSRunningApplication?) {
        // Ignore TrueBlack itself (its menu panel and Settings window), so
        // opening them doesn't change what the rules apply to.
        guard let app, app.processIdentifier != ProcessInfo.processInfo.processIdentifier,
              let bundleID = app.bundleIdentifier else { return }
        let front = FrontApp(bundleID: bundleID, name: app.localizedName ?? bundleID)
        guard front != frontApp else { return }
        frontApp = front
        onChange?()
    }

    private func load() {
        guard let data = defaults.data(forKey: rulesKey),
              let decoded = try? JSONDecoder().decode([AppRule].self, from: data) else { return }
        rules = decoded
    }

    private func save() {
        if let data = try? JSONEncoder().encode(rules) { defaults.set(data, forKey: rulesKey) }
    }

    /// Off where shadow detail matters (photos, video), full strength in
    /// dark-UI apps where most of the screen is near-black background.
    static let presets: [AppRule] = [
        AppRule(bundleID: "com.adobe.LightroomClassicCC7", name: "Adobe Lightroom Classic", strength: 0),
        AppRule(bundleID: "com.adobe.lightroomCC", name: "Adobe Lightroom", strength: 0),
        AppRule(bundleID: "com.adobe.Photoshop", name: "Adobe Photoshop", strength: 0),
        AppRule(bundleID: "com.todesktop.230313mzl4w4u92", name: "Cursor", strength: 1),
        AppRule(bundleID: "com.apple.FinalCut", name: "Final Cut Pro", strength: 0),
        AppRule(bundleID: "com.mitchellh.ghostty", name: "Ghostty", strength: 1),
        AppRule(bundleID: "com.colliderli.iina", name: "IINA", strength: 0),
        AppRule(bundleID: "com.googlecode.iterm2", name: "iTerm", strength: 1),
        AppRule(bundleID: "com.apple.Photos", name: "Photos", strength: 0),
        AppRule(bundleID: "com.apple.QuickTimePlayerX", name: "QuickTime Player", strength: 0),
        AppRule(bundleID: "com.tinyspeck.slackmacgap", name: "Slack", strength: 1),
        AppRule(bundleID: "com.apple.Terminal", name: "Terminal", strength: 1),
        AppRule(bundleID: "com.apple.TV", name: "TV", strength: 0),
        AppRule(bundleID: "org.videolan.vlc", name: "VLC", strength: 0),
        AppRule(bundleID: "com.microsoft.VSCode", name: "Visual Studio Code", strength: 1),
        AppRule(bundleID: "net.whatsapp.WhatsApp", name: "WhatsApp", strength: 1),
        AppRule(bundleID: "com.apple.dt.Xcode", name: "Xcode", strength: 1),
    ]
}
