import Foundation

@main
enum CoreSelfTest {
    private static var failures = 0

    static func main() {
        check(approximately(TelemetryConversions.volts(fromMillivolts: 12_345), 12.345), "voltage conversion")
        check(TelemetryConversions.volts(fromMillivolts: -1) == nil, "invalid voltage")
        check(TelemetryConversions.amps(fromMilliamps: 1_500) == 1.5, "positive current conversion")
        check(TelemetryConversions.amps(fromMilliamps: -2_000) == -2, "signed current conversion")
        check(approximately(TelemetryConversions.celsius(fromDeciKelvin: 3_031), 29.95), "temperature conversion")
        check(TelemetryConversions.celsius(fromDeciKelvin: 0) == nil, "zero temperature")
        check(TelemetryConversions.celsius(fromDeciKelvin: 9_999) == nil, "invalid temperature")
        check(TelemetryConversions.watts(volts: 12, amps: 1.5) == 18, "charging watts")
        check(TelemetryConversions.watts(volts: 12, amps: -1.5) == -18, "discharging watts")
        check(TelemetryConversions.watts(volts: nil, amps: 1) == nil, "missing voltage")
        check(TelemetryConversions.capacityHealth(fullChargeMAh: 4_500, designMAh: 5_000) == 90, "capacity health")
        check(TelemetryConversions.capacityHealth(fullChargeMAh: 4_500, designMAh: 0) == nil, "zero design capacity")
        check(TelemetryConversions.capacityHealth(fullChargeMAh: nil, designMAh: 5_000) == nil, "missing full-charge capacity")

        var history = HistoryStore()
        let now = Date(timeIntervalSince1970: 10_000)
        history.append(watts: -10, at: now.addingTimeInterval(-3_601), retention: 3_600)
        history.append(watts: 15, at: now, retention: 3_600)
        check(history.samples.count == 1 && history.samples.first?.watts == 15, "history retention")

        var accumulator = EnergyAccumulator()
        accumulator.append(watts: 10, at: now)
        accumulator.append(watts: 10, at: now.addingTimeInterval(3_600))
        check(accumulator.chargedWh == 0, "long energy gap ignored")
        accumulator.reset()
        accumulator.append(watts: 10, at: now)
        accumulator.append(watts: 10, at: now.addingTimeInterval(60))
        check(approximately(accumulator.chargedWh, 10.0 / 60.0), "charged energy accumulation")
        accumulator.append(watts: -10, at: now.addingTimeInterval(120))
        check(accumulator.dischargedWh == 0, "linear energy transition")
        accumulator.append(watts: -10, at: now.addingTimeInterval(180))
        check(approximately(accumulator.dischargedWh, 10.0 / 60.0), "discharged energy accumulation")

        let snapshot = TelemetrySnapshot(
            battery: BatteryTelemetry(
                percentage: 73,
                state: .charging,
                powerWatts: 18.44,
                timeToFullMinutes: 87
            ),
            adapter: AdapterTelemetry(), diagnostics: [], timestamp: .now
        )
        check(TelemetryFormatter.menuBar(snapshot: snapshot, format: .percentageAndWatts, signed: true) == "73% · +18.4 W", "menu-bar formatting")
        check(TelemetryFormatter.watts(18.44, signed: true) == "+18.4 W", "signed positive wattage")
        check(TelemetryFormatter.watts(-18.44, signed: true) == "-18.4 W", "signed negative wattage")
        check(TelemetryFormatter.watts(-18.44, signed: false) == "18.4 W", "unsigned formatting")
        check(TelemetryFormatter.watts(nil) == "Unavailable", "unavailable wattage")
        check(TelemetryFormatter.menuBar(snapshot: snapshot, format: .watts, signed: false) == "18.4 W", "watts-only menu")
        check(TelemetryFormatter.menuBar(snapshot: snapshot, format: .percentageAndTime, signed: true) == "73% · 1h 27m", "charge-time menu")
        check(
            TelemetryFormatter.menuBar(snapshot: snapshot, format: .percentageWattsAndTime, signed: true) == "73% · +18.4 W · 1h 27m",
            "combined charging menu"
        )

        let discharging = TelemetrySnapshot(
            battery: BatteryTelemetry(
                percentage: 61,
                state: .discharging,
                powerWatts: -12.3,
                timeToEmptyMinutes: 245
            ),
            adapter: AdapterTelemetry(isConnected: false),
            diagnostics: [],
            timestamp: .now
        )
        check(
            TelemetryFormatter.menuBar(snapshot: discharging, format: .percentageAndTime, signed: true) == "61% · 4h 5m",
            "discharge-time menu"
        )
        check(
            TelemetryFormatter.menuBar(snapshot: discharging, format: .percentageWattsAndTime, signed: true) == "61% · -12.3 W · 4h 5m",
            "combined discharging menu"
        )

        check(TelemetryFormatter.duration(minutes: 0) == "Now", "zero duration")
        check(TelemetryFormatter.duration(minutes: 42) == "42 min", "minute duration")
        check(TelemetryFormatter.duration(minutes: 120) == "2 hr", "hour duration")
        check(TelemetryFormatter.duration(minutes: 137) == "2 hr 17 min", "mixed duration")
        check(TelemetryFormatter.duration(minutes: nil) == "Calculating…", "unknown duration")
        check(TelemetryFormatter.compactDuration(minutes: 137) == "2h 17m", "compact duration")
        check(TelemetryFormatter.compactDuration(minutes: nil) == "…", "unknown compact duration")

        check(TelemetryFormatter.batteryFlow(10.14) == "10.1 W into battery", "charging flow")
        check(TelemetryFormatter.batteryFlow(-8.26) == "8.3 W from battery", "discharging flow")
        check(TelemetryFormatter.batteryFlow(-0.1) == "≈0 W (idle)", "idle flow")
        check(TelemetryFormatter.batteryFlow(nil) == "Unavailable", "unavailable flow")
        check(TelemetryFormatter.wattHours(1.234) == "1.23 Wh", "watt-hour formatting")
        check(
            TelemetryFormatter.cRate(currentAmps: 1.0, fullChargeCapacityMAh: 5_000) == "0.20 C charging",
            "C-rate formatting"
        )

        if failures == 0 {
            print("Core self-test passed: 43 checks")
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
