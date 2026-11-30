import Foundation

/// Measures real battery savings: alternates TrueBlack off / on for whole
/// battery-telemetry intervals (~1 minute each) and compares average power.
///
/// Sequence: sync (off, discarded) → off → on → off → on.
/// Alternating cancels out slow drift such as background work ramping down.
@MainActor
final class SavingsTest: ObservableObject {
    enum Phase: Equatable {
        case idle
        case syncing
        case measuring(on: Bool)
        case done
        case failed(String)
    }

    static let rounds = 2

    @Published private(set) var phase: Phase = .idle
    @Published private(set) var offReadings: [Double] = []
    @Published private(set) var onReadings: [Double] = []

    /// Forces TrueBlack off (false), on (true) or back to normal (nil).
    var setOverride: ((Bool?) -> Void)?

    var isRunning: Bool {
        switch phase {
        case .syncing, .measuring: return true
        default: return false
        }
    }

    var totalSteps: Int { 1 + 2 * Self.rounds }
    var completedSteps: Int { (phase == .syncing ? 0 : 1) + offReadings.count + onReadings.count }

    var offAverage: Double? { offReadings.isEmpty ? nil : offReadings.reduce(0, +) / Double(offReadings.count) }
    var onAverage: Double? { onReadings.isEmpty ? nil : onReadings.reduce(0, +) / Double(onReadings.count) }
    var savedWatts: Double? {
        guard let off = offAverage, let on = onAverage else { return nil }
        return off - on
    }
    var savedPercent: Double? {
        guard let off = offAverage, let saved = savedWatts, off > 0 else { return nil }
        return saved / off * 100
    }
    /// Extra battery time at this workload: off/on − 1.
    var extraBatteryPercent: Double? {
        guard let off = offAverage, let on = onAverage, on > 0 else { return nil }
        return (off / on - 1) * 100
    }

    func start(supported: Bool) {
        guard supported else {
            phase = .failed("This Mac doesn't report system power, so the test can't run.")
            return
        }
        offReadings = []
        onReadings = []
        phase = .syncing
        setOverride?(false)
    }

    func cancel() {
        phase = .idle
        setOverride?(nil)
    }

    func dismiss() {
        if !isRunning { phase = .idle }
    }

    func handle(_ reading: PowerReading) {
        defer { if phase != .idle { log.info("savings test: \(String(describing: self.phase), privacy: .public) off=\(self.offReadings) on=\(self.onReadings)") } }
        switch phase {
        case .syncing:
            // This interval started before the test; discard it. The next
            // one is fully "off".
            phase = .measuring(on: false)
        case .measuring(let on):
            if on { onReadings.append(reading.watts) } else { offReadings.append(reading.watts) }
            if onReadings.count >= Self.rounds && offReadings.count >= Self.rounds {
                phase = .done
                setOverride?(nil)
            } else {
                phase = .measuring(on: !on)
                setOverride?(!on)
            }
        default:
            break
        }
    }
}
