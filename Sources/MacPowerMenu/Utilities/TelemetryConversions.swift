import Foundation

enum TelemetryConversions {
    static func volts(fromMillivolts value: Double?) -> Double? {
        guard let value, value.isFinite, value >= 0 else { return nil }
        return value / 1_000
    }

    static func amps(fromMilliamps value: Double?) -> Double? {
        guard let value, value.isFinite else { return nil }
        return value / 1_000
    }

    /// AppleSmartBattery commonly reports temperature in deci-Kelvin.
    static func celsius(fromDeciKelvin value: Double?) -> Double? {
        guard let value, value.isFinite, value > 0 else { return nil }
        let result = (value / 10) - 273.15
        guard (-50...150).contains(result) else { return nil }
        return result
    }

    static func watts(volts: Double?, amps: Double?) -> Double? {
        guard let volts, let amps, volts.isFinite, amps.isFinite else { return nil }
        return volts * amps
    }

    static func capacityHealth(fullChargeMAh: Int?, designMAh: Int?) -> Double? {
        guard let fullChargeMAh, let designMAh, fullChargeMAh >= 0, designMAh > 0 else { return nil }
        return (Double(fullChargeMAh) / Double(designMAh)) * 100
    }
}
