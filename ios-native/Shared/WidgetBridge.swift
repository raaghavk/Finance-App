import Foundation

/// Shared App Group payload for the Home Screen widget.
/// Updated whenever allowance or this-month spend changes. No network.
enum WidgetBridge {
    static let suiteName = "group.app.zenith.native"
    static let leftKey = "leftThisMonth"
    static let allowanceKey = "monthlyAllowance"
    static let monthKey = "monthLabel"
    static let nameKey = "userName"

    static var defaults: UserDefaults {
        UserDefaults(suiteName: suiteName) ?? .standard
    }

    static func publish(left: Decimal, allowance: Decimal, monthLabel: String, userName: String) {
        let store = defaults
        store.set(NSDecimalNumber(decimal: left).doubleValue, forKey: leftKey)
        store.set(NSDecimalNumber(decimal: allowance).doubleValue, forKey: allowanceKey)
        store.set(monthLabel, forKey: monthKey)
        store.set(userName, forKey: nameKey)
    }

    static func snapshot() -> (left: Double, allowance: Double, month: String, name: String) {
        let store = defaults
        return (
            store.double(forKey: leftKey),
            store.double(forKey: allowanceKey),
            store.string(forKey: monthKey) ?? "",
            store.string(forKey: nameKey) ?? "You"
        )
    }
}
