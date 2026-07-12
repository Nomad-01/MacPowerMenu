import Foundation

struct HistoryStore: Sendable {
    private(set) var samples: [PowerSample] = []

    mutating func append(watts: Double, at date: Date = .now, retention: TimeInterval) {
        samples.append(PowerSample(timestamp: date, watts: watts))
        trim(referenceDate: date, retention: retention)
    }

    mutating func trim(referenceDate: Date = .now, retention: TimeInterval) {
        let cutoff = referenceDate.addingTimeInterval(-max(retention, 0))
        samples.removeAll { $0.timestamp < cutoff }
    }
}

struct EnergyAccumulator: Sendable {
    private(set) var chargedWh = 0.0
    private(set) var dischargedWh = 0.0
    private var previousWatts: Double?
    private var previousDate: Date?

    mutating func reset() {
        chargedWh = 0
        dischargedWh = 0
        previousWatts = nil
        previousDate = nil
    }

    mutating func append(watts: Double, at date: Date) {
        defer {
            previousWatts = watts
            previousDate = date
        }
        guard let previousWatts, let previousDate else { return }
        let seconds = date.timeIntervalSince(previousDate)
        guard seconds > 0, seconds <= 60 else { return }
        let wattHours = ((previousWatts + watts) / 2) * seconds / 3_600
        if wattHours >= 0 {
            chargedWh += wattHours
        } else {
            dischargedWh += abs(wattHours)
        }
    }
}
