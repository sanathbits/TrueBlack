import AppKit

/// Dims everything except the active window by placing a click-through black
/// overlay on each chosen screen, ordered directly below the front window.
///
/// Window positions and owners come from CGWindowList, which doesn't need
/// Screen Recording permission (only window titles would).
@MainActor
final class FocusDimmer {
    private(set) var isActive = false
    private var overlays: [NSWindow] = []
    private var shown = false
    private var pollTimer: Timer?
    private var observers: [NSObjectProtocol] = []

    /// 0...1, how dark background windows get.
    var opacity: Double = 0.85 {
        didSet { overlays.forEach { $0.backgroundColor = NSColor.black.withAlphaComponent(opacity) } }
    }

    /// Displays that get an overlay. Others are left alone.
    var displays: Set<CGDirectDisplayID> = [] {
        didSet {
            guard displays != oldValue, isActive else { return }
            buildOverlays()
            update()
        }
    }

    func setActive(_ active: Bool) {
        guard active != isActive else { return }
        isActive = active
        if active {
            buildOverlays()
            startObserving()
            update()
        } else {
            stopObserving()
            cancelPendingHide()
            hide(thenRemove: true)
        }
    }

    // MARK: - Overlays

    private func buildOverlays() {
        overlays.forEach { $0.orderOut(nil) }
        shown = false
        overlays = NSScreen.screens.filter {
            Displays.displayID($0).map(displays.contains) ?? false
        }.map { screen in
            let window = NSWindow(contentRect: screen.frame, styleMask: .borderless, backing: .buffered, defer: false)
            window.isReleasedWhenClosed = false
            window.isOpaque = false
            window.hasShadow = false
            window.backgroundColor = NSColor.black.withAlphaComponent(opacity)
            window.ignoresMouseEvents = true // taps and clicks pass straight through
            window.level = .normal
            window.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenAuxiliary]
            window.setFrame(screen.frame, display: false)
            window.alphaValue = 0
            return window
        }
    }

    /// Last re-order per overlay, to rate-limit corrections the window server
    /// doesn't honour (it ignores some cross-display / cross-Space orderings).
    private var lastAction: [Int: (anchor: Int, at: Date)] = [:]

    private func update() {
        guard isActive else { return }
        guard let front = NSWorkspace.shared.frontmostApplication else { return }
        let pid = front.processIdentifier
        // TrueBlack's own menu panel / Settings window: leave things as they are.
        if pid == ProcessInfo.processInfo.processIdentifier { return }

        let list = (CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID)
            as? [[String: Any]]) ?? []
        let windows = Self.normalWindows(in: list) // front to back
        let overlayNumbers = Set(overlays.map(\.windowNumber))
        func visible(_ w: WindowEntry) -> Bool { !overlayNumbers.contains(w.number) && w.alpha > 0.05 }

        // The active window: the app's front-most visible, real-sized window.
        guard !overlays.isEmpty, let active = windows.first(where: {
            $0.pid == pid && visible($0) && $0.bounds.width >= 60 && $0.bounds.height >= 60
        }) else {
            scheduleHide() // app has no window on screen (e.g. Finder on the desktop)
            return
        }
        cancelPendingHide()

        // The overlay on the active window's display, if that display is dimmed.
        // When the active window is on an undimmed display (say, an external
        // monitor), every dimmed display is simply covered.
        let activeOverlay = overlays.max(by: {
            Self.overlap(Self.cgFrame($0), active.bounds) < Self.overlap(Self.cgFrame($1), active.bounds)
        }).flatMap { Self.overlap(Self.cgFrame($0), active.bounds) > 0 ? $0 : nil }

        // Apps like Chrome draw one window as several stacked windows (tab strip,
        // toolbar, page). Keep the app's whole run at the top of that display
        // bright: anchor the overlay below the last window of that run.
        var anchor = active.number
        if let activeOverlay {
            let activeScreen = Self.cgFrame(activeOverlay)
            let displayStack = windows.filter { visible($0) && $0.bounds.intersects(activeScreen) }
            if let start = displayStack.firstIndex(where: { $0.number == active.number }) {
                for w in displayStack[start...] {
                    guard w.pid == pid else { break }
                    anchor = w.number
                }
            }
        }

        // Window order only matters per display, so: the active display's overlay
        // goes directly behind the anchor; other displays' overlays go in front
        // of everything on their display.
        for overlay in overlays {
            let screen = Self.cgFrame(overlay)
            let stack = windows.filter {
                $0.number == overlay.windowNumber || (visible($0) && $0.bounds.intersects(screen))
            }.map(\.number)

            if overlay === activeOverlay {
                if let i = stack.firstIndex(of: anchor), stack.indices.contains(i + 1),
                   stack[i + 1] == overlay.windowNumber { continue }
                guard allowAction(overlay, anchor: anchor) else { continue }
                overlay.order(.below, relativeTo: anchor)
                log.info("dimmer: overlay ordered below window \(anchor)")
            } else if stack.first != overlay.windowNumber {
                guard allowAction(overlay, anchor: 0) else { continue }
                overlay.orderFrontRegardless()
                log.info("dimmer: overlay brought to front of its display")
            }
        }
        show()
    }

    private func allowAction(_ overlay: NSWindow, anchor: Int) -> Bool {
        let now = Date()
        if let last = lastAction[overlay.windowNumber], last.anchor == anchor, now.timeIntervalSince(last.at) < 2 {
            return false
        }
        lastAction[overlay.windowNumber] = (anchor, now)
        return true
    }

    private struct WindowEntry {
        var number: Int
        var pid: pid_t
        var bounds: CGRect
        var alpha: Double
    }

    private static func normalWindows(in list: [[String: Any]]) -> [WindowEntry] {
        list.compactMap { info in
            guard (info[kCGWindowLayer as String] as? Int) == 0,
                  let number = info[kCGWindowNumber as String] as? Int,
                  let dict = info[kCGWindowBounds as String] as? NSDictionary,
                  let bounds = CGRect(dictionaryRepresentation: dict) else { return nil }
            return WindowEntry(number: number, pid: info[kCGWindowOwnerPID as String] as? pid_t ?? 0,
                               bounds: bounds, alpha: info[kCGWindowAlpha as String] as? Double ?? 1)
        }
    }

    private static func overlap(_ a: CGRect, _ b: CGRect) -> CGFloat {
        let i = a.intersection(b)
        return i.isNull ? 0 : i.width * i.height
    }

    /// Window frame in window-server coordinates (top-left origin of the main display).
    private static func cgFrame(_ window: NSWindow) -> CGRect {
        let mainHeight = NSScreen.screens.first?.frame.height ?? 0
        let f = window.frame
        return CGRect(x: f.minX, y: mainHeight - f.maxY, width: f.width, height: f.height)
    }

    /// Hiding waits a moment: switching apps, clicking the desktop or a window
    /// briefly closing shouldn't flash the overlay off and back on.
    private var pendingHide: DispatchWorkItem?

    private func scheduleHide() {
        guard shown, pendingHide == nil else { return }
        let work = DispatchWorkItem { [weak self] in
            MainActor.assumeIsolated {
                guard let self else { return }
                self.pendingHide = nil
                self.hide(thenRemove: false)
            }
        }
        pendingHide = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5, execute: work)
    }

    private func cancelPendingHide() {
        pendingHide?.cancel()
        pendingHide = nil
    }

    private func show() {
        guard !shown else { return }
        shown = true
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.2
            overlays.forEach { $0.animator().alphaValue = 1 }
        }
    }

    private func hide(thenRemove remove: Bool) {
        let windows = overlays
        if remove { overlays = [] }
        guard shown || remove else { return }
        shown = false
        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = 0.2
            windows.forEach { $0.animator().alphaValue = 0 }
        }, completionHandler: {
            if remove { windows.forEach { $0.orderOut(nil) } }
        })
    }

    // MARK: - Observing

    private func startObserving() {
        let workspace = NSWorkspace.shared.notificationCenter
        observers.append(workspace.addObserver(forName: NSWorkspace.didActivateApplicationNotification,
                                               object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.update() }
        })
        observers.append(workspace.addObserver(forName: NSWorkspace.activeSpaceDidChangeNotification,
                                               object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.update() }
        })
        observers.append(NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, self.isActive else { return }
                self.buildOverlays()
                self.update()
            }
        })
        // Catches window switches inside the same app (no notification for those).
        pollTimer = Timer.scheduledTimer(withTimeInterval: 0.4, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.update() }
        }
    }

    private func stopObserving() {
        pollTimer?.invalidate()
        pollTimer = nil
        observers.forEach {
            NSWorkspace.shared.notificationCenter.removeObserver($0)
            NotificationCenter.default.removeObserver($0)
        }
        observers.removeAll()
    }
}
