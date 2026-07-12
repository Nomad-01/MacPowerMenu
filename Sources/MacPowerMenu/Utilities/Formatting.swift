import Foundation

enum MenuBarDisplayFormat: String, CaseIterable, Identifiable {
    case watts
    case percentageAndWatts
    case percentageAndTime
    case percentageWattsAndTime
    case iconAndWatts

    var id: String { rawValue }

    var title: String {
        switch self {
        case .watts: "Wattage"
        case .percentageAndWatts: "Percentage · Wattage"
        case .percentageAndTime: "Percentage · Time Estimate"
        case .percentageWattsAndTime: "Percentage · Wattage · Time Estimate"
        case .iconAndWatts: "Icon + Wattage"
        }
    }
}

enum TemperatureUnit: String, CaseIterable, Identifiable {
    case celsius
    case fahrenheit

    var id: String { rawValue }
    var symbol: String { self == .celsius ? "°C" : "°F" }
}

enum TelemetryFormatter {
    static func watts(_ value: Double?, signed: Bool = true) -> String {
        guard let value, value.isFinite else { return "Unavailable" }
        if signed {
            return String(format: "%+.1f W", value)
        }
        return String(format: "%.1f W", abs(value))
    }

    static func menuBar(snapshot: TelemetrySnapshot, format: MenuBarDisplayFormat, signed: Bool) -> String {
        let watts = watts(snapshot.battery.powerWatts, signed: signed)
        let percentage = snapshot.battery.percentage.map { String(format: "%.0f%%", $0) } ?? "—%"
        return switch format {
        case .watts, .iconAndWatts:
            watts
        case .percentageAndWatts:
            "\(percentage) · \(watts)"
        case .percentageAndTime:
            if let estimate = compactTimeEstimate(snapshot: snapshot) {
                "\(percentage) · \(estimate)"
            } else {
                percentage
            }
        case .percentageWattsAndTime:
            if let estimate = compactTimeEstimate(snapshot: snapshot) {
                "\(percentage) · \(watts) · \(estimate)"
            } else {
                "\(percentage) · \(watts)"
            }
        }
    }

    static func decimal(_ value: Double?, unit: String, decimals: Int = 1) -> String {
        guard let value, value.isFinite else { return "Unavailable" }
        return String(format: "%.*f %@", decimals, value, unit)
    }

    static func temperature(_ celsius: Double?, unit: TemperatureUnit) -> String {
        guard let celsius else { return "Unavailable" }
        let value = unit == .celsius ? celsius : (celsius * 9 / 5) + 32
        return decimal(value, unit: unit.symbol)
    }

    static func duration(minutes: Int?) -> String {
        guard let minutes, minutes >= 0 else { return "Calculating…" }
        if minutes == 0 { return "Now" }
        let hours = minutes / 60
        let remainingMinutes = minutes % 60
        if hours == 0 { return "\(remainingMinutes) min" }
        if remainingMinutes == 0 { return "\(hours) hr" }
        return "\(hours) hr \(remainingMinutes) min"
    }

    static func compactDuration(minutes: Int?) -> String {
        guard let minutes, minutes >= 0 else { return "…" }
        if minutes == 0 { return "Now" }
        let hours = minutes / 60
        let remainingMinutes = minutes % 60
        if hours == 0 { return "\(remainingMinutes)m" }
        if remainingMinutes == 0 { return "\(hours)h" }
        return "\(hours)h \(remainingMinutes)m"
    }

    private static func compactTimeEstimate(snapshot: TelemetrySnapshot) -> String? {
        switch snapshot.battery.state {
        case .charging:
            return compactDuration(minutes: snapshot.battery.timeToFullMinutes)
        case .discharging where !snapshot.adapter.isConnected:
            return compactDuration(minutes: snapshot.battery.timeToEmptyMinutes)
        case .discharging, .full, .acPower, .unknown:
            return nil
        }
    }

    static func batteryFlow(_ watts: Double?) -> String {
        guard let watts, watts.isFinite else { return "Unavailable" }
        if abs(watts) < 0.25 { return "≈0 W (idle)" }
        if watts > 0 { return String(format: "%.1f W into battery", watts) }
        return String(format: "%.1f W from battery", abs(watts))
    }

    static func wattHours(_ value: Double?) -> String {
        guard let value, value.isFinite else { return "Unavailable" }
        if abs(value) < 0.01 { return "0.00 Wh" }
        return String(format: "%.2f Wh", value)
    }

    static func cRate(currentAmps: Double?, fullChargeCapacityMAh: Int?) -> String {
        guard let currentAmps, let fullChargeCapacityMAh, fullChargeCapacityMAh > 0 else {
            return "Unavailable"
        }
        let rate = abs(currentAmps) / (Double(fullChargeCapacityMAh) / 1_000)
        if rate < 0.005 { return "≈0 C" }
        let direction = currentAmps > 0 ? "charging" : "discharging"
        return String(format: "%.2f C %@", rate, direction)
    }
}
