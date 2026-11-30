import Foundation
import IOKit
import IOKit.ps

/// Average whole-system power over one battery-telemetry interval.
struct PowerReading {
    var watts: Double
    var seconds: Int
}

/// Battery level, power source, Low Power Mode, and system power draw.
///
/// Power comes from the battery controller's telemetry (AppleSmartBattery →
/// PowerTelemetryData). macOS refreshes it roughly once a minute, but keeps
/// running totals (AccumulatedSystemLoad, in mW per sample, and a sample
/// count), so the difference between two refreshes is an exact average.
/// No permissions are needed.
@MainActor
final class PowerMonitor: ObservableObject {
    @Published private(set) var onBattery = false
    @Published private(set) var batteryPercent: Int?
    @Published private(set) var lowPowerMode = ProcessInfo.processInfo.isLowPowerModeEnabled
    /// Latest system power in watts (nil until the first reading).
    @Published private(set) var watts: Double?
    /// True once `watts` is a full-interval average rather than a snapshot.
    @Published private(set) var isAverage = false
    @Published private(set) var supportsTelemetry = false

    /// Power source, battery level or Low Power Mode changed.
    var onPowerStateChange: (() -> Void)?
    /// A new full-interval average is available.
    var onReading: ((PowerReading) -> Void)?

    private var lastAccumulator: (load: Int64, count: Int64)?
    private var timer: Timer?
    private var runLoopSource: CFRunLoopSource?
    private var lowPowerObserver: NSObjectProtocol?
    private static weak var current: PowerMonitor?

    init() {
        PowerMonitor.current = self
        refreshPowerSource()
        poll()

        if let source = IOPSNotificationCreateRunLoopSource({ _ in
            DispatchQueue.main.async {
                MainActor.assumeIsolated { PowerMonitor.current?.refreshPowerSource() }
            }
        }, nil)?.takeRetainedValue() {
            CFRunLoopAddSource(CFRunLoopGetMain(), source, .defaultMode)
            runLoopSource = source
        }
        lowPowerObserver = NotificationCenter.default.addObserver(
            forName: .NSProcessInfoPowerStateDidChange, object: nil, queue: .main
        ) { _ in
            MainActor.assumeIsolated { PowerMonitor.current?.refreshPowerSource() }
        }
        setFastPolling(false)
    }

    /// Poll every second during a savings test (tighter phase boundaries),
    /// otherwise every 5 seconds.
    func setFastPolling(_ fast: Bool) {
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: fast ? 1 : 5, repeats: true) { _ in
            MainActor.assumeIsolated { PowerMonitor.current?.poll() }
        }
    }

    func refreshPowerSource() {
        let info = IOPSCopyPowerSourcesInfo().takeRetainedValue()
        let providing = IOPSGetProvidingPowerSourceType(info)?.takeUnretainedValue() as String?
        var percent: Int?
        let sources = IOPSCopyPowerSourcesList(info).takeRetainedValue() as [CFTypeRef]
        for source in sources {
            guard let desc = IOPSGetPowerSourceDescription(info, source)?.takeUnretainedValue() as? [String: Any],
                  desc[kIOPSTypeKey] as? String == kIOPSInternalBatteryType,
                  let current = desc[kIOPSCurrentCapacityKey] as? Int,
                  let max = desc[kIOPSMaxCapacityKey] as? Int, max > 0 else { continue }
            percent = Int((Double(current) / Double(max) * 100).rounded())
        }
        let battery = providing == kIOPSBatteryPowerValue
        let lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
        let changed = battery != onBattery || percent != batteryPercent || lowPower != lowPowerMode
        onBattery = battery
        batteryPercent = percent
        lowPowerMode = lowPower
        if changed { onPowerStateChange?() }
    }

    func poll() {
        guard let props = Self.batteryProperties() else { return }

        if let telemetry = props["PowerTelemetryData"] as? [String: Any],
           let load = Self.int(telemetry["AccumulatedSystemLoad"]),
           let count = Self.int(telemetry["SystemLoadAccumulatorCount"]) {
            supportsTelemetry = true
            if let last = lastAccumulator {
                if count > last.count {
                    let reading = PowerReading(watts: Double(load - last.load) / Double(count - last.count) / 1000,
                                               seconds: Int(count - last.count))
                    watts = reading.watts
                    isAverage = true
                    lastAccumulator = (load, count)
                    log.info("power: \(reading.watts, format: .fixed(precision: 2)) W over \(reading.seconds) s")
                    onReading?(reading)
                } else if count < last.count {
                    lastAccumulator = (load, count) // counters reset
                }
            } else {
                lastAccumulator = (load, count)
                if let snapshot = Self.int(telemetry["SystemLoad"]), snapshot > 0 {
                    watts = Double(snapshot) / 1000
                }
            }
            return
        }

        // Older Macs: battery discharge current × voltage (only meaningful on battery).
        if let amps = Self.int(props["InstantAmperage"] ?? props["Amperage"]),
           let volts = Self.int(props["Voltage"]), amps < 0 {
            watts = Double(-amps) * Double(volts) / 1_000_000
        }
    }

    // MARK: - IOKit

    private static func batteryProperties() -> [String: Any]? {
        let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleSmartBattery"))
        guard service != 0 else { return nil }
        defer { IOObjectRelease(service) }
        var props: Unmanaged<CFMutableDictionary>?
        guard IORegistryEntryCreateCFProperties(service, &props, kCFAllocatorDefault, 0) == KERN_SUCCESS else { return nil }
        return props?.takeRetainedValue() as? [String: Any]
    }

    /// IOKit stores signed values as unsigned 64-bit; int64Value reinterprets them.
    private static func int(_ value: Any?) -> Int64? {
        (value as? NSNumber)?.int64Value
    }
}
