import AppKit
import SwiftUI

struct MenuContentView: View {
    @ObservedObject var sampler: SamplingService
    @ObservedObject var settings: AppSettings
    @ObservedObject var launchAtLogin: LaunchAtLoginService
    let windowCoordinator: WindowCoordinator

    private var battery: BatteryTelemetry { sampler.snapshot.battery }

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                statusHeader

                SectionCard(title: "Current Status") {
                    MetricRow(label: "Battery", value: battery.percentage.map { String(format: "%.0f%%", $0) } ?? "Unavailable")
                    MetricRow(label: "State", value: battery.state.rawValue.capitalized)
                    MetricRow(label: "Battery power", value: TelemetryFormatter.watts(battery.powerWatts, signed: true))
                    if battery.state == .charging {
                        MetricRow(label: "Time to 100%", value: TelemetryFormatter.duration(minutes: battery.timeToFullMinutes))
                    } else if battery.state == .discharging && !sampler.snapshot.adapter.isConnected {
                        MetricRow(label: "Time remaining", value: TelemetryFormatter.duration(minutes: battery.timeToEmptyMinutes))
                    }
                    MetricRow(label: "Voltage", value: TelemetryFormatter.decimal(battery.voltageVolts, unit: "V", decimals: 2))
                    MetricRow(label: "Current", value: TelemetryFormatter.decimal(battery.currentAmps, unit: "A", decimals: 2))
                    MetricRow(label: "Temperature", value: TelemetryFormatter.temperature(battery.temperatureCelsius, unit: settings.temperatureUnit))
                }

                SectionCard(title: "Battery Health") {
                    MetricRow(label: "Cycle count", value: battery.cycleCount.map(String.init) ?? "Unavailable")
                    MetricRow(label: "Condition", value: battery.condition ?? "Unavailable")
                    MetricRow(label: "Design capacity", value: capacity(battery.designCapacityMAh))
                    MetricRow(label: "Full-charge capacity", value: capacity(battery.fullChargeCapacityMAh))
                    MetricRow(label: "Capacity health", value: TelemetryFormatter.decimal(battery.capacityHealthPercent, unit: "%"))
                }

                SectionCard(title: "Power Adapter") {
                    MetricRow(label: "Connected", value: sampler.snapshot.adapter.isConnected ? "Yes" : "No")
                    MetricRow(label: "Adapter", value: sampler.snapshot.adapter.name ?? "Unavailable")
                    MetricRow(label: "Manufacturer", value: sampler.snapshot.adapter.manufacturer ?? "Unavailable")
                    MetricRow(label: "Model", value: sampler.snapshot.adapter.model ?? "Unavailable")
                    MetricRow(label: "Negotiated capability", value: TelemetryFormatter.decimal(sampler.snapshot.adapter.ratedWatts, unit: "W", decimals: 0))
                    MetricRow(label: "Negotiated voltage", value: TelemetryFormatter.decimal(sampler.snapshot.adapter.negotiatedVoltageVolts, unit: "V", decimals: 1))
                    MetricRow(label: "Negotiated current limit", value: TelemetryFormatter.decimal(sampler.snapshot.adapter.negotiatedCurrentAmps, unit: "A", decimals: 2))
                    MetricRow(label: "Battery flow", value: TelemetryFormatter.batteryFlow(battery.powerWatts))
                    Text("Battery flow is the measured power entering or leaving the battery. Negotiated voltage/current are limits, not live draw. Wall draw also powers the Mac itself and includes conversion losses.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                SectionCard(title: "Power Insights") {
                    MetricRow(label: "1-minute average", value: TelemetryFormatter.watts(sampler.averagePower(minutes: 1), signed: true))
                    MetricRow(label: "5-minute average", value: TelemetryFormatter.watts(sampler.averagePower(minutes: 5), signed: true))
                    MetricRow(label: "15-minute average", value: TelemetryFormatter.watts(sampler.averagePower(minutes: 15), signed: true))
                    if sampler.snapshot.adapter.isConnected {
                        MetricRow(label: "Energy added this session", value: TelemetryFormatter.wattHours(sampler.sessionChargedWh))
                    } else {
                        MetricRow(label: "Energy used this session", value: TelemetryFormatter.wattHours(sampler.sessionDischargedWh))
                    }
                    MetricRow(label: "Approx. energy remaining", value: TelemetryFormatter.wattHours(remainingEnergyWh))
                    MetricRow(label: "Charge rate", value: TelemetryFormatter.cRate(
                        currentAmps: battery.currentAmps,
                        fullChargeCapacityMAh: battery.fullChargeCapacityMAh
                    ))
                    MetricRow(
                        label: "Peak charge (history)",
                        value: sampler.peakChargingPower.map {
                            TelemetryFormatter.watts($0, signed: false)
                        } ?? "No charging samples yet"
                    )
                    MetricRow(
                        label: "Peak discharge (history)",
                        value: sampler.peakDischargingPower.map {
                            TelemetryFormatter.watts($0, signed: false)
                        } ?? "No discharging samples yet"
                    )
                    MetricRow(label: "Low Power Mode", value: sampler.snapshot.system.isLowPowerModeEnabled ? "On" : "Off")
                    MetricRow(label: "Thermal state", value: sampler.snapshot.system.thermalState.rawValue)
                }

                SectionCard(title: "Recent History") {
                    HistoryChartView(samples: sampler.samples)
                }

                HStack {
                    Button("Diagnostics") {
                        windowCoordinator.showDiagnostics(sampler: sampler)
                    }
                    Button("Settings…") {
                        windowCoordinator.showSettings(
                            settings: settings,
                            launchAtLogin: launchAtLogin
                        )
                    }
                    Spacer()
                    Button("Quit") { NSApplication.shared.terminate(nil) }
                }
                .buttonStyle(.borderless)
                .font(.callout)
            }
            .padding(14)
        }
        .frame(width: 390, height: 680)
    }

    private var statusHeader: some View {
        HStack(spacing: 10) {
            Image(systemName: battery.state.symbolName)
                .font(.title2)
                .symbolRenderingMode(.hierarchical)
            VStack(alignment: .leading, spacing: 2) {
                Text(TelemetryFormatter.watts(battery.powerWatts, signed: true))
                    .font(.title2.weight(.semibold))
                    .monospacedDigit()
                Text("+ charging · − discharging")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            if settings.isPaused {
                Label("Paused", systemImage: "pause.circle")
                    .foregroundStyle(.secondary)
            } else if sampler.isStale {
                Label("Stale", systemImage: "clock.badge.exclamationmark")
                    .foregroundStyle(.orange)
            } else if sampler.isRefreshing {
                ProgressView().controlSize(.small)
            }
            Button {
                Task { await sampler.refresh(historyMinutes: settings.historyMinutes) }
            } label: {
                Image(systemName: "arrow.clockwise")
            }
            .buttonStyle(.plain)
            .help("Refresh now")
            .disabled(sampler.isRefreshing)
        }
    }

    private func capacity(_ value: Int?) -> String {
        value.map { "\($0.formatted()) mAh" } ?? "Unavailable"
    }

    private var remainingEnergyWh: Double? {
        guard let capacityMAh = battery.currentCapacityMAh,
              let voltage = battery.voltageVolts,
              capacityMAh >= 0,
              voltage > 0 else { return nil }
        return (Double(capacityMAh) / 1_000) * voltage
    }
}

@MainActor
final class WindowCoordinator: ObservableObject {
    private var controllers: [String: NSWindowController] = [:]

    func showDiagnostics(sampler: SamplingService) {
        showWindow(
            id: "diagnostics",
            title: "Telemetry Diagnostics",
            size: NSSize(width: 580, height: 420),
            content: DiagnosticsView(sampler: sampler)
        )
    }

    func showSettings(settings: AppSettings, launchAtLogin: LaunchAtLoginService) {
        showWindow(
            id: "settings",
            title: "MacPowerMenu Settings",
            size: NSSize(width: 460, height: 430),
            content: SettingsView(settings: settings, launchAtLogin: launchAtLogin)
        )
    }

    private func showWindow<Content: View>(
        id: String,
        title: String,
        size: NSSize,
        content: Content
    ) {
        let controller: NSWindowController
        if let existing = controllers[id], let window = existing.window {
            window.contentViewController = NSHostingController(rootView: content)
            controller = existing
        } else {
            let window = NSWindow(
                contentRect: NSRect(origin: .zero, size: size),
                styleMask: [.titled, .closable, .miniaturizable, .resizable],
                backing: .buffered,
                defer: false
            )
            window.title = title
            window.minSize = NSSize(width: min(size.width, 420), height: min(size.height, 300))
            window.contentViewController = NSHostingController(rootView: content)
            window.isReleasedWhenClosed = false
            window.center()
            controller = NSWindowController(window: window)
            controllers[id] = controller
        }

        NSApplication.shared.activate(ignoringOtherApps: true)
        DispatchQueue.main.async {
            controller.showWindow(nil)
            controller.window?.makeKeyAndOrderFront(nil)
            controller.window?.orderFrontRegardless()
        }
    }
}
