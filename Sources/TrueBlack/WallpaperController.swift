import AppKit

/// Swaps every screen's wallpaper to a solid black image and restores the
/// original afterwards. Originals are kept in UserDefaults so they survive a
/// crash or reboot.
@MainActor
final class WallpaperController {
    private let defaults = UserDefaults.standard
    private let savedKey = "originalWallpapers"

    private lazy var blackURL: URL = Self.makeBlackImage()

    func applyBlack() {
        var saved = defaults.dictionary(forKey: savedKey) as? [String: String] ?? [:]
        for screen in NSScreen.screens {
            if let current = NSWorkspace.shared.desktopImageURL(for: screen), !isBlack(current) {
                saved[Self.key(for: screen)] = current.absoluteString
            }
            try? NSWorkspace.shared.setDesktopImageURL(blackURL, for: screen, options: [
                .imageScaling: NSNumber(value: NSImageScaling.scaleAxesIndependently.rawValue),
                .allowClipping: true,
                .fillColor: NSColor.black,
            ])
        }
        defaults.set(saved, forKey: savedKey)
    }

    /// Restores only screens that are currently showing our black image, so a
    /// wallpaper the user picked by hand is never overwritten.
    func restore() {
        let saved = defaults.dictionary(forKey: savedKey) as? [String: String] ?? [:]
        for screen in NSScreen.screens {
            guard let current = NSWorkspace.shared.desktopImageURL(for: screen), isBlack(current) else { continue }
            guard let string = saved[Self.key(for: screen)],
                  let url = URL(string: string),
                  FileManager.default.fileExists(atPath: url.path) else { continue }
            try? NSWorkspace.shared.setDesktopImageURL(url, for: screen, options: [:])
        }
    }

    private func isBlack(_ url: URL) -> Bool {
        url.standardizedFileURL.path == blackURL.standardizedFileURL.path
    }

    /// Stable per-display key (display UUID survives reboots and re-plugging).
    private static func key(for screen: NSScreen) -> String {
        if let number = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber,
           let uuid = CGDisplayCreateUUIDFromDisplayID(number.uint32Value)?.takeRetainedValue(),
           let string = CFUUIDCreateString(nil, uuid) as String? {
            return string
        }
        return screen.localizedName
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
