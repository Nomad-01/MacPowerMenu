import SwiftUI

@main
struct MacPowerMenuApp: App {
    @StateObject private var settings: AppSettings
    @StateObject private var sampler: SamplingService
    @StateObject private var launchAtLogin: LaunchAtLoginService
    @StateObject private var windowCoordinator: WindowCoordinator

    init() {
        let settings = AppSettings()
        let sampler = SamplingService()
        _settings = StateObject(wrappedValue: settings)
        _sampler = StateObject(wrappedValue: sampler)
        _launchAtLogin = StateObject(wrappedValue: LaunchAtLoginService())
        _windowCoordinator = StateObject(wrappedValue: WindowCoordinator())
        sampler.start(settings: settings)
    }

    var body: some Scene {
        MenuBarExtra {
            MenuContentView(
                sampler: sampler,
                settings: settings,
                launchAtLogin: launchAtLogin,
                windowCoordinator: windowCoordinator
            )
        } label: {
            menuBarLabel
        }
        .menuBarExtraStyle(.window)

        Settings {
            SettingsView(settings: settings, launchAtLogin: launchAtLogin)
        }

        Window("Telemetry Diagnostics", id: "diagnostics") {
            DiagnosticsView(sampler: sampler)
        }
        .defaultSize(width: 580, height: 420)
    }

    @ViewBuilder
    private var menuBarLabel: some View {
        let title = TelemetryFormatter.menuBar(
            snapshot: sampler.snapshot,
            format: settings.menuBarFormat,
            signed: settings.signedWattage
        )
        if settings.menuBarFormat == .iconAndWatts {
            Label(title, systemImage: sampler.snapshot.battery.state.symbolName)
        } else {
            Text(title)
        }
    }
}
