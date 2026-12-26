import Foundation

extension UserDefaults {
    /// Moves here the settings saved under another identifier of the app, except the ones that already are here.
    public func takeSettings(from identifier: String) {
        guard let earlier = persistentDomain(forName: identifier) else { return }
        for (key, value) in earlier where object(forKey: key) == nil {
            set(value, forKey: key)
        }
        removePersistentDomain(forName: identifier)
    }
}
