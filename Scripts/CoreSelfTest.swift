import Foundation

@main
enum CoreSelfTest {
    private static var failures = 0

    static func main() {
        check(approximately(TelemetryConversions.volts(fromMillivolts: 12_345), 12.345), "voltage conversion")
        check(TelemetryConversions.volts(fromMillivolts: -1) == nil, "invalid voltage")
        check(TelemetryConversions.amps(fromMilliamps: -2_000) == -2, "signed current conversion")
        check(approximately(TelemetryConversions.celsius(fromDeciKelvin: 3_031), 29.95), "temperature conversion")
        check(TelemetryConversions.celsius(fromDeciKelvin: 9_999) == nil, "invalid temperature")
        check(TelemetryConversions.watts(volts: 12, amps: 1.5) == 18, "charging watts")
        check(TelemetryConversions.watts(volts: 12, amps: -1.5) == -18, "discharging watts")
        check(TelemetryConversions.capacityHealth(fullChargeMAh: 4_500, designMAh: 5_000) == 90, "capacity health")

        var history = HistoryStore()
        let now = Date(timeIntervalSince1970: 10_000)
        history.append(watts: -10, at: now.addingTimeInterval(-3_601), retention: 3_600)
        history.append(watts: 15, at: now, retention: 3_600)
        check(history.samples.count == 1 && history.samples.first?.watts == 15, "history retention")

        let snapshot = TelemetrySnapshot(
            battery: BatteryTelemetry(percentage: 73, state: .charging, powerWatts: 18.44),
            adapter: AdapterTelemetry(), diagnostics: [], timestamp: .now
        )
        check(TelemetryFormatter.menuBar(snapshot: snapshot, format: .percentageAndWatts, signed: true) == "73% · +18.4 W", "menu-bar formatting")
        check(TelemetryFormatter.watts(-18.44, signed: false) == "18.4 W", "unsigned formatting")

        if failures == 0 {
            print("Core self-test passed: 11 checks")
        } else {
            print("Core self-test failed: \(failures) check(s)")
            exit(1)
        }
    }

    private static func check(_ condition: @autoclosure () -> Bool, _ name: String) {
        if !condition() {
            failures += 1
            print("FAIL: \(name)")
        }
    }

    private static func approximately(_ value: Double?, _ expected: Double) -> Bool {
        guard let value else { return false }
        return abs(value - expected) < 0.001
    }
}
