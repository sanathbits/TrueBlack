import AppKit
import CoreGraphics

/// Crushes near-black tones to pure black, system-wide, by rewriting each
/// display's gamma (transfer) table. This runs in the display pipeline itself,
/// so it costs no CPU/GPU per frame and needs no Screen Recording permission.
///
/// The curve, for an input level x in 0...1 with black point t and knee k = 2.5t:
///   x <= t      -> 0               (pixel off: app backgrounds, panels)
///   t < x < k   -> smooth ease from 0 up to k, meeting the identity line with
///                  slope 1, so dark surfaces (cards, chat bubbles, hover
///                  states) stay visible as separate layers
///   x >= k      -> x               (colours, mid-tones and text untouched)
///
/// The maximum black point is deliberately modest (14%): typical dark-mode
/// backgrounds sit at 4–12%, while UI surfaces layered on top sit at 12–25%.
/// Crushing those too makes apps unreadable and saves little extra power.
///
/// The result is then fed through the display's original (calibrated) table.
final class GammaController {
    private struct Table {
        var r: [CGGammaValue]
        var g: [CGGammaValue]
        var b: [CGGammaValue]
    }

    /// Black point at 100% aggressiveness.
    static let maxThreshold = 0.14
    /// Knee position relative to the black point.
    static let kneeFactor = 2.5

    private var originals: [CGDirectDisplayID: Table] = [:]

    static func threshold(forStrength strength: Double) -> Double {
        max(0, min(1, strength)) * maxThreshold
    }

    /// Resets every display to its ColorSync profile and remembers those tables
    /// as the baseline we compose our curve onto.
    func captureOriginals() {
        CGDisplayRestoreColorSyncSettings()
        originals.removeAll()
        for id in onlineDisplays() {
            if let table = readTable(id) { originals[id] = table }
        }
    }

    /// Applies the curve to `displays`; every other display keeps its own
    /// original table.
    func apply(strength: Double, displays: Set<CGDirectDisplayID>) {
        let t = Self.threshold(forStrength: strength)
        guard t > 0.0001, !displays.isEmpty else { restore(); return }

        for id in onlineDisplays() {
            if originals[id] == nil, let table = readTable(id) { originals[id] = table }
            guard let orig = originals[id] else { continue }
            guard displays.contains(id) else {
                CGSetDisplayTransferByTable(id, UInt32(orig.r.count), orig.r, orig.g, orig.b)
                continue
            }

            let n = orig.r.count
            var r = [CGGammaValue](repeating: 0, count: n)
            var g = [CGGammaValue](repeating: 0, count: n)
            var b = [CGGammaValue](repeating: 0, count: n)
            for i in 0..<n {
                let f = Self.curve(Double(i) / Double(n - 1), t: t)
                r[i] = Self.sample(orig.r, at: f)
                g[i] = Self.sample(orig.g, at: f)
                b[i] = Self.sample(orig.b, at: f)
            }
            CGSetDisplayTransferByTable(id, UInt32(n), r, g, b)
        }
    }

    func restore() {
        CGDisplayRestoreColorSyncSettings()
    }

    // MARK: - Helpers

    static func curve(_ x: Double, t: Double) -> Double {
        let k = min(1, kneeFactor * t)
        if t <= 0 || x >= k { return x }
        if x <= t { return 0 }
        // Quadratic ease: g(0) = 0, g(1) = 1, slope at the knee = 1.
        let u = (x - t) / (k - t)
        let a = -t / k
        return k * (a * u * u + (1 - a) * u)
    }

    /// Linear interpolation into a gamma table at position f (0...1).
    private static func sample(_ table: [CGGammaValue], at f: Double) -> CGGammaValue {
        let pos = f * Double(table.count - 1)
        let lo = Int(pos.rounded(.down))
        let hi = min(lo + 1, table.count - 1)
        let frac = CGGammaValue(pos - Double(lo))
        return table[lo] + (table[hi] - table[lo]) * frac
    }

    private func onlineDisplays() -> [CGDirectDisplayID] {
        var count: UInt32 = 0
        guard CGGetOnlineDisplayList(0, nil, &count) == .success, count > 0 else { return [] }
        var ids = [CGDirectDisplayID](repeating: 0, count: Int(count))
        guard CGGetOnlineDisplayList(count, &ids, &count) == .success else { return [] }
        return Array(ids.prefix(Int(count)))
    }

    private func readTable(_ id: CGDirectDisplayID) -> Table? {
        var capacity = CGDisplayGammaTableCapacity(id)
        if capacity < 2 { capacity = 256 }
        var r = [CGGammaValue](repeating: 0, count: Int(capacity))
        var g = [CGGammaValue](repeating: 0, count: Int(capacity))
        var b = [CGGammaValue](repeating: 0, count: Int(capacity))
        var sampleCount: UInt32 = 0
        guard CGGetDisplayTransferByTable(id, capacity, &r, &g, &b, &sampleCount) == .success,
              sampleCount >= 2 else { return nil }
        let n = Int(sampleCount)
        return Table(r: Array(r.prefix(n)), g: Array(g.prefix(n)), b: Array(b.prefix(n)))
    }
}
