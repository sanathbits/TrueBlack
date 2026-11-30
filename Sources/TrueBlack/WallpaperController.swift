import AppKit

/// Swaps screens' wallpaper to a solid black image and restores the
/// original afterwards. Originals are kept in UserDefaults so they survive a
/// crash or reboot.
@MainActor
final class WallpaperController {
    private let defaults = UserDefaults.standard
    private let savedKey = "originalWallpapers"

    private lazy var blackURL: URL = Self.makeBlackImage()

    /// Puts the black image on screens where `wantsBlack` is true and gives
    /// the others their original wallpaper back. Only screens currently showing
    /// our black image are restored, so a wallpaper the user picked by hand is
    /// never overwritten.
    func update(wantsBlack: (NSScreen) -> Bool) {
        var saved = defaults.dictionary(forKey: savedKey) as? [String: String] ?? [:]
        for screen in NSScreen.screens {
            let key = Self.key(for: screen)
            let current = NSWorkspace.shared.desktopImageURL(for: screen)
            let showingBlack = current.map(isBlack) ?? false
            if wantsBlack(screen) {
                guard !showingBlack else { continue }
                if let current { saved[key] = current.absoluteString }
                try? NSWorkspace.shared.setDesktopImageURL(blackURL, for: screen, options: [
                    .imageScaling: NSNumber(value: NSImageScaling.scaleAxesIndependently.rawValue),
                    .allowClipping: true,
                    .fillColor: NSColor.black,
                ])
            } else if showingBlack, let url = original(for: key, saved: saved) {
                try? NSWorkspace.shared.setDesktopImageURL(url, for: screen, options: [:])
            }
        }
        defaults.set(saved, forKey: savedKey)
    }

    func restore() {
        update { _ in false }
    }

    /// The screen's saved wallpaper. A screen plugged in while the black
    /// wallpaper was on inherits it without us saving an original; for those,
    /// fall back to another screen's original, then the macOS default.
    private func original(for key: String, saved: [String: String]) -> URL? {
        let candidates = [saved[key]] + saved.values.sorted().map(Optional.some)
            + ["file:///System/Library/CoreServices/DefaultDesktop.heic"]
        return candidates.lazy.compactMap { $0.flatMap(URL.init(string:)) }
            .first { FileManager.default.fileExists(atPath: $0.path) }
    }

    private func isBlack(_ url: URL) -> Bool {
        url.standardizedFileURL.path == blackURL.standardizedFileURL.path
    }

    /// Stable per-display key (display UUID survives reboots and re-plugging).
    private static func key(for screen: NSScreen) -> String {
        Displays.displayID(screen).map(Displays.uuid) ?? screen.localizedName
    }

    private static func makeBlackImage() -> URL {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("TrueBlack", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let url = dir.appendingPathComponent("black.png")
        if FileManager.default.fileExists(atPath: url.path) { return url }

        let size = 64
        if let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size,
                                      bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                      colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0) {
            NSGraphicsContext.saveGraphicsState()
            NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
            NSColor.black.setFill()
            NSRect(x: 0, y: 0, width: size, height: size).fill()
            NSGraphicsContext.restoreGraphicsState()
            try? rep.representation(using: .png, properties: [:])?.write(to: url)
        }
        return url
    }
}
