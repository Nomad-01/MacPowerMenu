import Foundation
import IOKit
import IOKit.ps

struct IOKitTelemetryProvider: TelemetryProviding {
    func fetchSnapshot() async -> TelemetrySnapshot {
        let now = Date()
        let powerSource = powerSourceDescription()
        guard let service = batteryService() else {
            let percentage = percentage(from: powerSource)
            return TelemetrySnapshot(
                battery: BatteryTelemetry(percentage: percentage, state: state(from: powerSource)),
                adapter: AdapterTelemetry(isConnected: isSystemOnACPower() || isACConnected(from: powerSource)),
                diagnostics: [],
                timestamp: now
            )
        }
        defer { IOObjectRelease(service) }

        let voltageRaw = number(property: "Voltage", service: service)
        let currentRaw = signedCurrent(property: "Amperage", service: service)
            ?? signedCurrent(property: "InstantAmperage", service: service)
        let temperatureRaw = number(property: "Temperature", service: service)
        let voltage = TelemetryConversions.volts(fromMillivolts: voltageRaw)
        let current = TelemetryConversions.amps(fromMilliamps: currentRaw)
        let watts = TelemetryConversions.watts(volts: voltage, amps: current)

        let design = integer(property: "DesignCapacity", service: service)
        let full = integer(property: "AppleRawMaxCapacity", service: service)
            ?? integer(property: "MaxCapacity", service: service)
        let currentCapacity = integer(property: "AppleRawCurrentCapacity", service: service)
            ?? integer(property: "CurrentCapacity", service: service)
        let batteryData = dictionary(property: "BatteryData", service: service)
        let cellVoltages = numberArray(in: batteryData, key: "CellVoltage")
        let cellSpread = cellVoltages.isEmpty
            ? nil
            : (cellVoltages.max() ?? 0) - (cellVoltages.min() ?? 0)
        // Some Apple Silicon systems briefly report ExternalConnected=false while
        // the supported IOPS source already reports AC. Treat either as connected.
        let connected = (bool(property: "ExternalConnected", service: service) ?? false)
            || isSystemOnACPower()
            || isACConnected(from: powerSource)
        let charging = bool(property: "IsCharging", service: service) ?? false
        let fullyCharged = bool(property: "FullyCharged", service: service) ?? false
        let resolvedState: PowerState
        if fullyCharged {
            resolvedState = .full
        } else if charging {
            resolvedState = .charging
        } else if let current, current < -0.05 {
            resolvedState = .discharging
        } else {
            resolvedState = connected ? .acPower : .discharging
        }

        let adapterDetails = dictionary(property: "AdapterDetails", service: service)
        let adapterWatts = number(in: adapterDetails, keys: ["Watts", "AdapterWattage"])
        let adapterName = string(in: adapterDetails, keys: ["Name", "Description"])
        let adapterVoltage = TelemetryConversions.volts(
            fromMillivolts: number(in: adapterDetails, keys: ["AdapterVoltage", "Voltage"])
        )
        let adapterCurrent = TelemetryConversions.amps(
            fromMilliamps: number(in: adapterDetails, keys: ["Current"])
        )

        let battery = BatteryTelemetry(
            percentage: percentage(from: powerSource) ?? percentage(service: service),
            state: resolvedState,
            powerWatts: watts,
            voltageVolts: voltage,
            currentAmps: current,
            temperatureCelsius: TelemetryConversions.celsius(fromDeciKelvin: temperatureRaw),
            timeToFullMinutes: estimatedMinutes(for: kIOPSTimeToFullChargeKey, from: powerSource),
            timeToEmptyMinutes: estimatedMinutes(for: kIOPSTimeToEmptyKey, from: powerSource),
            currentCapacityMAh: currentCapacity,
            cycleCount: integer(property: "CycleCount", service: service),
            condition: batteryCondition(from: powerSource, service: service)
                ?? string(property: "BatteryHealth", service: service)
                ?? string(property: "Condition", service: service),
            designCapacityMAh: design,
            fullChargeCapacityMAh: full,
            capacityHealthPercent: TelemetryConversions.capacityHealth(fullChargeMAh: full, designMAh: design),
            cellVoltagesMillivolts: cellVoltages,
            cellVoltageSpreadMillivolts: cellSpread
        )

        let adapter = AdapterTelemetry(
            isConnected: connected,
            ratedWatts: adapterWatts,
            name: adapterName,
            manufacturer: string(in: adapterDetails, keys: ["Manufacturer"]),
            model: string(in: adapterDetails, keys: ["Model"]),
            negotiatedVoltageVolts: adapterVoltage,
            negotiatedCurrentAmps: adapterCurrent,
            isChargingCapable: connected ? (adapterWatts.map { $0 > 0 } ?? true) : false
        )

        var diagnostics = makeDiagnostics(
            timestamp: now,
            voltageRaw: voltageRaw,
            voltage: voltage,
            currentRaw: currentRaw,
            current: current,
            temperatureRaw: temperatureRaw,
            temperature: battery.temperatureCelsius,
            watts: watts
        )
        diagnostics.append(contentsOf: cellDiagnostics(
            voltagesMillivolts: cellVoltages,
            spreadMillivolts: cellSpread,
            timestamp: now
        ))
        let processInfo = ProcessInfo.processInfo
        let system = SystemTelemetry(
            isLowPowerModeEnabled: processInfo.isLowPowerModeEnabled,
            thermalState: thermalState(from: processInfo.thermalState)
        )
        return TelemetrySnapshot(
            battery: battery,
            adapter: adapter,
            system: system,
            diagnostics: diagnostics,
            timestamp: now
        )
    }

    private func batteryService() -> io_registry_entry_t? {
        let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleSmartBattery"))
        return service == IO_OBJECT_NULL ? nil : service
    }

    private func powerSourceDescription() -> [String: Any]? {
        guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let sources = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() as? [CFTypeRef],
              let source = sources.first,
              let description = IOPSGetPowerSourceDescription(info, source)?.takeUnretainedValue()
        else { return nil }
        return description as? [String: Any]
    }

    private func property(_ key: String, service: io_registry_entry_t) -> Any? {
        IORegistryEntryCreateCFProperty(service, key as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue()
    }

    private func number(property key: String, service: io_registry_entry_t) -> Double? {
        (property(key, service: service) as? NSNumber)?.doubleValue
    }

    private func integer(property key: String, service: io_registry_entry_t) -> Int? {
        guard let number = property(key, service: service) as? NSNumber else { return nil }
        return number.intValue
    }

    private func bool(property key: String, service: io_registry_entry_t) -> Bool? {
        (property(key, service: service) as? NSNumber)?.boolValue
    }

    private func string(property key: String, service: io_registry_entry_t) -> String? {
        property(key, service: service) as? String
    }

    private func dictionary(property key: String, service: io_registry_entry_t) -> [String: Any]? {
        property(key, service: service) as? [String: Any]
    }

    private func signedCurrent(property key: String, service: io_registry_entry_t) -> Double? {
        guard let number = property(key, service: service) as? NSNumber else { return nil }
        let raw = number.int64Value
        if raw > Int64(Int32.max), raw <= Int64(UInt32.max) {
            return Double(raw - (Int64(UInt32.max) + 1))
        }
        return Double(raw)
    }

    private func number(in dictionary: [String: Any]?, keys: [String]) -> Double? {
        guard let dictionary else { return nil }
        return keys.lazy.compactMap { (dictionary[$0] as? NSNumber)?.doubleValue }.first
    }

    private func string(in dictionary: [String: Any]?, keys: [String]) -> String? {
        guard let dictionary else { return nil }
        for key in keys {
            if let value = dictionary[key] as? String { return value }
            if let value = dictionary[key] as? NSNumber { return value.stringValue }
        }
        return nil
    }

    private func numberArray(in dictionary: [String: Any]?, key: String) -> [Double] {
        guard let values = dictionary?[key] as? [Any] else { return [] }
        return values.compactMap { ($0 as? NSNumber)?.doubleValue }
    }

    private func percentage(from description: [String: Any]?) -> Double? {
        guard let current = (description?[kIOPSCurrentCapacityKey] as? NSNumber)?.doubleValue,
              let maximum = (description?[kIOPSMaxCapacityKey] as? NSNumber)?.doubleValue,
              maximum > 0 else { return nil }
        return (current / maximum) * 100
    }

    private func estimatedMinutes(for key: String, from description: [String: Any]?) -> Int? {
        guard let value = (description?[key] as? NSNumber)?.intValue, value >= 0 else { return nil }
        return value
    }

    private func percentage(service: io_registry_entry_t) -> Double? {
        guard let current = number(property: "AppleRawCurrentCapacity", service: service)
                ?? number(property: "CurrentCapacity", service: service),
              let maximum = number(property: "AppleRawMaxCapacity", service: service)
                ?? number(property: "MaxCapacity", service: service),
              maximum > 0 else { return nil }
        return (current / maximum) * 100
    }

    private func state(from description: [String: Any]?) -> PowerState {
        if (description?[kIOPSIsChargedKey] as? NSNumber)?.boolValue == true { return .full }
        if (description?[kIOPSIsChargingKey] as? NSNumber)?.boolValue == true { return .charging }
        return isACConnected(from: description) ? .acPower : .discharging
    }

    private func batteryCondition(
        from description: [String: Any]?,
        service: io_registry_entry_t
    ) -> String? {
        if let condition = description?[kIOPSBatteryHealthConditionKey] as? String,
           !condition.isEmpty {
            return condition
        }

        // On current Apple Silicon hardware, IOPS can transiently report
        // "Check Battery" even while System Information reports Normal.
        // PermanentFailureStatus is the registry flag System Information uses
        // to distinguish a normal battery from one requiring service.
        if let failureStatus = integer(property: "PermanentFailureStatus", service: service) {
            return failureStatus == 0 ? "Normal" : "Service Recommended"
        }

        guard let health = description?[kIOPSBatteryHealthKey] as? String else { return nil }
        switch health {
        case kIOPSGoodValue:
            return "Normal"
        case kIOPSFairValue, kIOPSPoorValue:
            return "Service Recommended"
        default:
            return health
        }
    }

    private func isACConnected(from description: [String: Any]?) -> Bool {
        (description?[kIOPSPowerSourceStateKey] as? String) == kIOPSACPowerValue
    }

    private func isSystemOnACPower() -> Bool {
        guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let sourceType = IOPSGetProvidingPowerSourceType(info)?.takeUnretainedValue()
        else { return false }
        return (sourceType as String) == kIOPSACPowerValue
    }

    private func makeDiagnostics(
        timestamp: Date,
        voltageRaw: Double?, voltage: Double?,
        currentRaw: Double?, current: Double?,
        temperatureRaw: Double?, temperature: Double?,
        watts: Double?
    ) -> [DiagnosticMetric] {
        [
            diagnostic("voltage", "Voltage", voltageRaw, "mV", voltage, "V", .ioRegistry, timestamp),
            diagnostic("current", "Current", currentRaw, "mA", current, "A", .ioRegistry, timestamp),
            diagnostic("temperature", "Temperature", temperatureRaw, "dK", temperature, "°C", .ioRegistry, timestamp),
            DiagnosticMetric(
                id: "power", name: "Battery power", rawValue: "voltage × current",
                normalizedValue: watts.map { String(format: "%.3f", $0) } ?? "Unavailable",
                unit: "W", source: .calculated, updatedAt: timestamp, isValid: watts != nil
            )
        ]
    }

    private func diagnostic(
        _ id: String, _ name: String, _ raw: Double?, _ rawUnit: String,
        _ normalized: Double?, _ unit: String, _ source: MetricSource, _ date: Date
    ) -> DiagnosticMetric {
        DiagnosticMetric(
            id: id,
            name: name,
            rawValue: raw.map { String(format: "%.3f %@", $0, rawUnit) } ?? "Unavailable",
            normalizedValue: normalized.map { String(format: "%.3f", $0) } ?? "Unavailable",
            unit: unit,
            source: source,
            updatedAt: date,
            isValid: normalized != nil
        )
    }

    private func cellDiagnostics(
        voltagesMillivolts: [Double],
        spreadMillivolts: Double?,
        timestamp: Date
    ) -> [DiagnosticMetric] {
        var metrics = voltagesMillivolts.enumerated().map { index, millivolts in
            DiagnosticMetric(
                id: "cell-voltage-\(index)",
                name: "Cell \(index + 1) voltage",
                rawValue: String(format: "%.0f mV", millivolts),
                normalizedValue: String(format: "%.3f", millivolts / 1_000),
                unit: "V",
                source: .ioRegistry,
                updatedAt: timestamp,
                isValid: millivolts > 0
            )
        }
        metrics.append(DiagnosticMetric(
            id: "cell-spread",
            name: "Cell voltage imbalance",
            rawValue: voltagesMillivolts.map { String(format: "%.0f", $0) }.joined(separator: ", "),
            normalizedValue: spreadMillivolts.map { String(format: "%.0f", $0) } ?? "Unavailable",
            unit: "mV",
            source: .calculated,
            updatedAt: timestamp,
            isValid: spreadMillivolts != nil
        ))
        return metrics
    }

    private func thermalState(from state: ProcessInfo.ThermalState) -> SystemThermalState {
        return switch state {
        case .nominal: .nominal
        case .fair: .fair
        case .serious: .serious
        case .critical: .critical
        @unknown default: .unknown
        }
    }
}
