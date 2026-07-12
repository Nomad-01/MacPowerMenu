import Foundation
import Combine

@MainActor
final class AppSettings: ObservableObject {
    private enum Key {
        static let refreshInterval = "refreshInterval"
        static let menuBarFormat = "menuBarFormat"
        static let signedWattage = "signedWattage"
        static let temperatureUnit = "temperatureUnit"
        static let historyMinutes = "historyMinutes"
        static let isPaused = "isPaused"
    }

    @Published var refreshInterval: Double { didSet { defaults.set(refreshInterval, forKey: Key.refreshInterval) } }
    @Published var menuBarFormat: MenuBarDisplayFormat { didSet { defaults.set(menuBarFormat.rawValue, forKey: Key.menuBarFormat) } }
    @Published var signedWattage: Bool { didSet { defaults.set(signedWattage, forKey: Key.signedWattage) } }
    @Published var temperatureUnit: TemperatureUnit { didSet { defaults.set(temperatureUnit.rawValue, forKey: Key.temperatureUnit) } }
    @Published var historyMinutes: Double { didSet { defaults.set(historyMinutes, forKey: Key.historyMinutes) } }
    @Published var isPaused: Bool { didSet { defaults.set(isPaused, forKey: Key.isPaused) } }

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        defaults.register(defaults: [
            Key.refreshInterval: 3.0,
            Key.menuBarFormat: MenuBarDisplayFormat.percentageWattsAndTime.rawValue,
            Key.signedWattage: true,
            Key.temperatureUnit: TemperatureUnit.celsius.rawValue,
            Key.historyMinutes: 60.0,
            Key.isPaused: false
        ])
        self.defaults = defaults
        refreshInterval = defaults.double(forKey: Key.refreshInterval)
        menuBarFormat = MenuBarDisplayFormat(rawValue: defaults.string(forKey: Key.menuBarFormat) ?? "") ?? .percentageWattsAndTime
        signedWattage = defaults.bool(forKey: Key.signedWattage)
        temperatureUnit = TemperatureUnit(rawValue: defaults.string(forKey: Key.temperatureUnit) ?? "") ?? .celsius
        historyMinutes = defaults.double(forKey: Key.historyMinutes)
        isPaused = defaults.bool(forKey: Key.isPaused)
    }
}
