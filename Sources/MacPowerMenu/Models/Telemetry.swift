import Foundation

enum PowerState: String, Sendable, CaseIterable {
    case charging
    case discharging
    case full
    case acPower = "AC power"
    case unknown

    var symbolName: String {
        switch self {
        case .charging: "battery.75percent.bolt"
        case .discharging: "battery.50percent"
        case .full: "battery.100percent"
        case .acPower: "powerplug"
        case .unknown: "battery.0percent"
        }
    }
}

enum MetricSource: String, Sendable {
    case powerSources = "IOKit Power Sources"
    case ioRegistry = "IORegistry AppleSmartBattery"
    case calculated = "Calculated"
}

enum SystemThermalState: String, Sendable {
    case nominal = "Nominal"
    case fair = "Fair"
    case serious = "Serious"
    case critical = "Critical"
    case unknown = "Unknown"
}

struct DiagnosticMetric: Identifiable, Sendable {
    let id: String
    let name: String
    let rawValue: String
    let normalizedValue: String
    let unit: String
    let source: MetricSource
    let updatedAt: Date
    let isValid: Bool
}

struct BatteryTelemetry: Sendable {
    var percentage: Double?
    var state: PowerState
    /// Positive means charging the battery; negative means discharging.
    var powerWatts: Double?
    var voltageVolts: Double?
    /// Positive means charging the battery; negative means discharging.
    var currentAmps: Double?
    var temperatureCelsius: Double?
    var timeToFullMinutes: Int?
    var timeToEmptyMinutes: Int?
    var currentCapacityMAh: Int?
    var cycleCount: Int?
    var condition: String?
    var designCapacityMAh: Int?
    var fullChargeCapacityMAh: Int?
    var capacityHealthPercent: Double?
    var cellVoltagesMillivolts: [Double] = []
    var cellVoltageSpreadMillivolts: Double?

    static let unavailable = BatteryTelemetry(state: .unknown)
}

struct SystemTelemetry: Sendable {
    var isLowPowerModeEnabled = false
    var thermalState: SystemThermalState = .unknown
}

struct AdapterTelemetry: Sendable {
    var isConnected = false
    var ratedWatts: Double?
    var name: String?
    var manufacturer: String?
    var model: String?
    var negotiatedVoltageVolts: Double?
    var negotiatedCurrentAmps: Double?
    var isChargingCapable: Bool?
}

struct TelemetrySnapshot: Sendable {
    var battery: BatteryTelemetry
    var adapter: AdapterTelemetry
    var system: SystemTelemetry = SystemTelemetry()
    var diagnostics: [DiagnosticMetric]
    var timestamp: Date

    static let unavailable = TelemetrySnapshot(
        battery: .unavailable,
        adapter: AdapterTelemetry(),
        diagnostics: [],
        timestamp: .distantPast
    )
}

struct PowerSample: Identifiable, Sendable {
    let id: UUID
    let timestamp: Date
    let watts: Double

    init(id: UUID = UUID(), timestamp: Date, watts: Double) {
        self.id = id
        self.timestamp = timestamp
        self.watts = watts
    }
}
