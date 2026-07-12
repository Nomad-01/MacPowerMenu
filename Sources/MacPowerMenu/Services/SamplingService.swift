import Foundation
import Combine

@MainActor
final class SamplingService: ObservableObject {
    @Published private(set) var snapshot: TelemetrySnapshot = .unavailable
    @Published private(set) var samples: [PowerSample] = []
    @Published private(set) var isRefreshing = false
    @Published private(set) var lastError: String?
    @Published private(set) var sessionStartedAt: Date?
    @Published private(set) var sessionChargedWh = 0.0
    @Published private(set) var sessionDischargedWh = 0.0

    private let provider: any TelemetryProviding
    private var history = HistoryStore()
    private var energy = EnergyAccumulator()
    private var lastAdapterConnected: Bool?
    private var samplingTask: Task<Void, Never>?

    init(provider: any TelemetryProviding = IOKitTelemetryProvider()) {
        self.provider = provider
    }

    var isStale: Bool {
        snapshot.timestamp != .distantPast && Date().timeIntervalSince(snapshot.timestamp) > 30
    }

    func start(settings: AppSettings) {
        stop()
        samplingTask = Task { [weak self, weak settings] in
            while !Task.isCancelled {
                guard let self, let settings else { return }
                if settings.isPaused {
                    try? await Task.sleep(nanoseconds: 1_000_000_000)
                    continue
                }
                await self.refresh(historyMinutes: settings.historyMinutes)
                let interval = UInt64(max(settings.refreshInterval, 1) * 1_000_000_000)
                try? await Task.sleep(nanoseconds: interval)
            }
        }
    }

    func stop() {
        samplingTask?.cancel()
        samplingTask = nil
    }

    func refresh(historyMinutes: Double) async {
        guard !isRefreshing else { return }
        isRefreshing = true
        defer { isRefreshing = false }
        let newSnapshot = await provider.fetchSnapshot()
        snapshot = newSnapshot
        if lastAdapterConnected == nil || lastAdapterConnected != newSnapshot.adapter.isConnected {
            energy.reset()
            sessionStartedAt = newSnapshot.timestamp
            sessionChargedWh = 0
            sessionDischargedWh = 0
        }
        if let watts = newSnapshot.battery.powerWatts {
            energy.append(watts: watts, at: newSnapshot.timestamp)
            sessionChargedWh = energy.chargedWh
            sessionDischargedWh = energy.dischargedWh
            history.append(watts: watts, at: newSnapshot.timestamp, retention: historyMinutes * 60)
        } else {
            history.trim(referenceDate: newSnapshot.timestamp, retention: historyMinutes * 60)
        }
        samples = history.samples
        lastAdapterConnected = newSnapshot.adapter.isConnected
        lastError = nil
    }

    func averagePower(minutes: Double) -> Double? {
        let cutoff = Date().addingTimeInterval(-minutes * 60)
        let values = samples.lazy.filter { $0.timestamp >= cutoff }.map(\.watts)
        guard !values.isEmpty else { return nil }
        return values.reduce(0, +) / Double(values.count)
    }

    var peakChargingPower: Double? {
        samples.lazy.map(\.watts).filter { $0 > 0 }.max()
    }

    var peakDischargingPower: Double? {
        samples.lazy.map(\.watts).filter { $0 < 0 }.min().map(abs)
    }
}
