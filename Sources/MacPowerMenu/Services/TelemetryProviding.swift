import Foundation

protocol TelemetryProviding: Sendable {
    func fetchSnapshot() async -> TelemetrySnapshot
}

struct MockTelemetryProvider: TelemetryProviding {
    var snapshot: TelemetrySnapshot

    func fetchSnapshot() async -> TelemetrySnapshot { snapshot }

    static let preview = MockTelemetryProvider(snapshot: TelemetrySnapshot(
        battery: BatteryTelemetry(
            percentage: 73,
            state: .charging,
            powerWatts: 18.4,
            voltageVolts: 12.12,
            currentAmps: 1.52,
            temperatureCelsius: 31.6,
            cycleCount: 84,
            condition: "Normal",
            designCapacityMAh: 6_245,
            fullChargeCapacityMAh: 5_930,
            capacityHealthPercent: 94.96
        ),
        adapter: AdapterTelemetry(isConnected: true, ratedWatts: 96, name: "USB-C Power Adapter", isChargingCapable: true),
        diagnostics: [],
        timestamp: .now
    ))
}
