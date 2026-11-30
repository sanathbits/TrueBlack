import AppKit
import CoreGraphics

/// Crushes near-black tones to pure black, system-wide, by rewriting each
/// display's gamma (transfer) table. This runs in the display pipeline itself,
/// so it costs no CPU/GPU per frame and needs no Screen Recording permission.
///
/// Two curves, for an input level x in 0...1 with black point t:
///
/// Keep text bright (default):
///   x <= t      -> 0
///   x > t       -> 1 - (1 - s)^m,  s = (x - t) / (1 - t)
///   An ease-out stretch that pins 0.6 grey (secondary text) to itself and
///   lifts bright tones a little, so text and its anti-aliased edges don't
///   lose brightness when the black point moves up.
///
/// Plain knee:
///   x <= t      -> 0
///   t < x < k   -> ramps 0 ... k
///   x >= k      -> x               (mid-tones and highlights untouched)
///
/// The result is then fed through the display's original (calibrated) table.
final class GammaController {
    private struct Table {
        var r: [CGGammaValue]
        var g: [CGGammaValue]
        var b: [CGGammaValue]
    }

    /// Strongest setting crushes everything below 35% to black.
    static let maxThreshold = 0.35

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

    /// Grey level that "Keep text bright" leaves unchanged.
    static let textPivot = 0.6

    func apply(strength: Double, keepTextBright: Bool) {
        let t = Self.threshold(forStrength: strength)
        guard t > 0.0001 else { restore(); return }
        let curve = Self.makeCurve(t: t, keepTextBright: keepTextBright)

        for id in onlineDisplays() {
            if originals[id] == nil, let table = readTable(id) { originals[id] = table }
            guard let orig = originals[id] else { continue }

            let n = orig.r.count
            var r = [CGGammaValue](repeating: 0, count: n)
            var g = [CGGammaValue](repeating: 0, count: n)
            var b = [CGGammaValue](repeating: 0, count: n)
            for i in 0..<n {
                let x = Double(i) / Double(n - 1)
                let f = curve(x)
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

    static func makeCurve(t: Double, keepTextBright: Bool) -> (Double) -> Double {
        if keepTextBright {
            // Solve 1 - (1 - s_p)^m = p so the pivot grey maps to itself.
            let p = textPivot
            let sp = (p - t) / (1 - t)
            let m = log(1 - p) / log(1 - sp)
            return { x in
                if x <= t { return 0 }
                let s = (x - t) / (1 - t)
                return min(1, 1 - pow(1 - s, m))
            }
        }
        let k = min(1.0, t * 2.2)
        return { x in
            if x <= t { return 0 }
            if x >= k { return x }
            return (x - t) / (k - t) * k
        }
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
