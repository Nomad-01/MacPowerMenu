import Foundation
import Testing
@testable import MacPowerMenu

@Suite("Telemetry conversions")
struct TelemetryConversionsTests {
    @Test func voltageConversion() {
        #expect(abs((TelemetryConversions.volts(fromMillivolts: 12_345) ?? 0) - 12.345) < 0.0001)
        #expect(TelemetryConversions.volts(fromMillivolts: -1) == nil)
    }

    @Test func currentConversionPreservesDirection() {
        #expect(TelemetryConversions.amps(fromMilliamps: 1_500) == 1.5)
        #expect(TelemetryConversions.amps(fromMilliamps: -2_000) == -2)
    }

    @Test func temperatureConversion() {
        #expect(abs((TelemetryConversions.celsius(fromDeciKelvin: 3_031) ?? 0) - 29.95) < 0.001)
        #expect(TelemetryConversions.celsius(fromDeciKelvin: 0) == nil)
        #expect(TelemetryConversions.celsius(fromDeciKelvin: 9_999) == nil)
    }

    @Test func wattageCalculationAndSignConvention() {
        #expect(TelemetryConversions.watts(volts: 12, amps: 1.5) == 18)
        #expect(TelemetryConversions.watts(volts: 12, amps: -1.5) == -18)
        #expect(TelemetryConversions.watts(volts: nil, amps: 1) == nil)
    }

    @Test func capacityHealth() {
        #expect(TelemetryConversions.capacityHealth(fullChargeMAh: 4_500, designMAh: 5_000) == 90)
        #expect(TelemetryConversions.capacityHealth(fullChargeMAh: 4_500, designMAh: 0) == nil)
        #expect(TelemetryConversions.capacityHealth(fullChargeMAh: nil, designMAh: 5_000) == nil)
    }
}

@Suite("History retention")
struct HistoryStoreTests {
    @Test func retentionTrimsOldSamples() {
        let now = Date(timeIntervalSince1970: 10_000)
        var store = HistoryStore()
        store.append(watts: -10, at: now.addingTimeInterval(-3_601), retention: 3_600)
        store.append(watts: 15, at: now, retention: 3_600)
        #expect(store.samples.count == 1)
        #expect(store.samples.first?.watts == 15)
    }

    @Test func energyAccumulatorSeparatesChargeAndDischarge() {
        let start = Date(timeIntervalSince1970: 10_000)
        var accumulator = EnergyAccumulator()
        accumulator.append(watts: 10, at: start)
        accumulator.append(watts: 10, at: start.addingTimeInterval(3_600))
        #expect(accumulator.chargedWh == 0) // Long gaps are intentionally ignored.

        accumulator.reset()
        accumulator.append(watts: 10, at: start)
        accumulator.append(watts: 10, at: start.addingTimeInterval(60))
        #expect(abs(accumulator.chargedWh - (10.0 / 60.0)) < 0.0001)
        accumulator.append(watts: -10, at: start.addingTimeInterval(120))
        #expect(accumulator.dischargedWh == 0) // Linear transition averages to zero.
        accumulator.append(watts: -10, at: start.addingTimeInterval(180))
        #expect(abs(accumulator.dischargedWh - (10.0 / 60.0)) < 0.0001)
    }
}

@Suite("Menu-bar formatting")
struct TelemetryFormatterTests {
    private let snapshot = TelemetrySnapshot(
        battery: BatteryTelemetry(percentage: 73, state: .charging, powerWatts: 18.44, timeToFullMinutes: 87),
        adapter: AdapterTelemetry(), diagnostics: [], timestamp: .now
    )

    @Test func signedAndUnsignedWattage() {
        #expect(TelemetryFormatter.watts(18.44, signed: true) == "+18.4 W")
        #expect(TelemetryFormatter.watts(-18.44, signed: true) == "-18.4 W")
        #expect(TelemetryFormatter.watts(-18.44, signed: false) == "18.4 W")
        #expect(TelemetryFormatter.watts(nil) == "Unavailable")
    }

    @Test func menuBarFormatting() {
        #expect(TelemetryFormatter.menuBar(snapshot: snapshot, format: .percentageAndWatts, signed: true) == "73% · +18.4 W")
        #expect(TelemetryFormatter.menuBar(snapshot: snapshot, format: .watts, signed: false) == "18.4 W")
        #expect(TelemetryFormatter.menuBar(snapshot: snapshot, format: .percentageAndTime, signed: true) == "73% · 1h 27m")
        #expect(TelemetryFormatter.menuBar(snapshot: snapshot, format: .percentageWattsAndTime, signed: true) == "73% · +18.4 W · 1h 27m")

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
        #expect(TelemetryFormatter.menuBar(snapshot: discharging, format: .percentageAndTime, signed: true) == "61% · 4h 5m")
        #expect(TelemetryFormatter.menuBar(snapshot: discharging, format: .percentageWattsAndTime, signed: true) == "61% · -12.3 W · 4h 5m")
    }

    @Test func durationFormatting() {
        #expect(TelemetryFormatter.duration(minutes: 0) == "Now")
        #expect(TelemetryFormatter.duration(minutes: 42) == "42 min")
        #expect(TelemetryFormatter.duration(minutes: 120) == "2 hr")
        #expect(TelemetryFormatter.duration(minutes: 137) == "2 hr 17 min")
        #expect(TelemetryFormatter.duration(minutes: nil) == "Calculating…")
        #expect(TelemetryFormatter.compactDuration(minutes: 137) == "2h 17m")
        #expect(TelemetryFormatter.compactDuration(minutes: nil) == "…")
    }

    @Test func batteryFlowFormatting() {
        #expect(TelemetryFormatter.batteryFlow(10.14) == "10.1 W into battery")
        #expect(TelemetryFormatter.batteryFlow(-8.26) == "8.3 W from battery")
        #expect(TelemetryFormatter.batteryFlow(-0.1) == "≈0 W (idle)")
        #expect(TelemetryFormatter.batteryFlow(nil) == "Unavailable")
        #expect(TelemetryFormatter.wattHours(1.234) == "1.23 Wh")
        #expect(TelemetryFormatter.cRate(currentAmps: 1.0, fullChargeCapacityMAh: 5_000) == "0.20 C charging")
    }
}
