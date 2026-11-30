import AppKit

/// A connected screen, identified by its display UUID (stable across reboots
/// and re-plugging, unlike the CGDirectDisplayID).
struct DisplayInfo: Identifiable, Equatable {
    let id: CGDirectDisplayID
    let uuid: String
    let name: String
    let isBuiltin: Bool
}

enum Displays {
    static func connected() -> [DisplayInfo] {
        NSScreen.screens.compactMap { screen in
            guard let id = displayID(screen) else { return nil }
            return DisplayInfo(id: id, uuid: uuid(id), name: screen.localizedName,
                               isBuiltin: CGDisplayIsBuiltin(id) != 0)
        }
    }

    static func displayID(_ screen: NSScreen) -> CGDirectDisplayID? {
        (screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value
    }

    static func uuid(_ id: CGDirectDisplayID) -> String {
        if let uuid = CGDisplayCreateUUIDFromDisplayID(id)?.takeRetainedValue(),
           let string = CFUUIDCreateString(nil, uuid) as String? {
            return string
        }
        return "display-\(id)"
    }
}
