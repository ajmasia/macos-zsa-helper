import Foundation

extension UserDefaults {
    /// Whether the app has never been used on this Mac. Only the first call can say so.
    ///
    /// Versions before 0.2.0 did not save this, but whoever used them usually has other things saved.
    public func isFirstUse() -> Bool {
        let earlier = ["used", "settings", "restingLayers"]
        defer { set(true, forKey: "used") }
        return earlier.allSatisfy { object(forKey: $0) == nil }
    }
}
