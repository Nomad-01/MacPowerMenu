import SwiftUI

struct SettingsView: View {
    @ObservedObject var settings: AppSettings
    @ObservedObject var launchAtLogin: LaunchAtLoginService

    var body: some View {
        Form {
            Section("Sampling") {
                Picker("Refresh interval", selection: $settings.refreshInterval) {
                    Text("1 second").tag(1.0)
                    Text("3 seconds").tag(3.0)
                    Text("5 seconds").tag(5.0)
                    Text("10 seconds").tag(10.0)
                    Text("30 seconds").tag(30.0)
                }
                Picker("History", selection: $settings.historyMinutes) {
                    Text("15 minutes").tag(15.0)
                    Text("30 minutes").tag(30.0)
                    Text("60 minutes").tag(60.0)
                    Text("2 hours").tag(120.0)
                }
                Toggle("Pause sampling", isOn: $settings.isPaused)
            }

            Section("Menu Bar") {
                Picker("Display", selection: $settings.menuBarFormat) {
                    ForEach(MenuBarDisplayFormat.allCases) { format in
                        Text(format.title).tag(format)
                    }
                }
                Toggle("Use signed wattage", isOn: $settings.signedWattage)
                Picker("Temperature", selection: $settings.temperatureUnit) {
                    Text("Celsius").tag(TemperatureUnit.celsius)
                    Text("Fahrenheit").tag(TemperatureUnit.fahrenheit)
                }
            }

            Section("System") {
                Toggle("Launch at login", isOn: Binding(
                    get: { launchAtLogin.isEnabled },
                    set: { launchAtLogin.setEnabled($0) }
                ))
                if let error = launchAtLogin.errorMessage {
                    Text(error)
                        .font(.caption)
                        .foregroundStyle(.red)
                }
            }
        }
        .formStyle(.grouped)
        .padding()
        .frame(width: 460, height: 430)
    }
}
