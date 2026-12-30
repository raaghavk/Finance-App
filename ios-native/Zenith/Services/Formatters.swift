import Foundation

enum Money {
    static let inr: NumberFormatter = {
        let f = NumberFormatter()
        f.numberStyle = .currency
        f.currencyCode = "INR"
        f.currencySymbol = "₹"
        f.locale = Locale(identifier: "en_IN")
        f.maximumFractionDigits = 0
        f.minimumFractionDigits = 0
        return f
    }()

    static let inrPrecise: NumberFormatter = {
        let f = NumberFormatter()
        f.numberStyle = .currency
        f.currencyCode = "INR"
        f.currencySymbol = "₹"
        f.locale = Locale(identifier: "en_IN")
        f.maximumFractionDigits = 2
        f.minimumFractionDigits = 0
        return f
    }()

    static func format(_ value: Decimal, precise: Bool = false) -> String {
        let n = NSDecimalNumber(decimal: value)
        return (precise ? inrPrecise : inr).string(from: n) ?? "₹\(n)"
    }

    static func format(_ value: Double, precise: Bool = false) -> String {
        format(Decimal(value), precise: precise)
    }

    static func format(_ value: Decimal, code: String, precise: Bool = true) -> String {
        if code == "INR" { return format(value, precise: precise) }
        let f = NumberFormatter()
        f.numberStyle = .currency
        f.currencyCode = code
        f.locale = Locale(identifier: "en_IN")
        f.maximumFractionDigits = precise ? 2 : 0
        return f.string(from: NSDecimalNumber(decimal: value)) ?? "\(code) \(value)"
    }
}

enum Dates {
    static func monthTitle(_ date: Date = .now) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_IN")
        f.setLocalizedDateFormatFromTemplate("MMMM yyyy")
        return f.string(from: date)
    }

    static func short(_ date: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_IN")
        f.setLocalizedDateFormatFromTemplate("d MMM")
        return f.string(from: date)
    }

    static func iso(_ date: Date) -> String {
        ExpenseParser.isoDate(date)
    }

    static func parseISO(_ value: String) -> Date {
        let parts = value.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return .now }
        return Calendar.current.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2])) ?? .now
    }

    static func isSameMonth(_ a: Date, _ b: Date, calendar: Calendar = .current) -> Bool {
        calendar.isDate(a, equalTo: b, toGranularity: .month)
    }
}

enum Haptics {
    static func light() {
        #if canImport(UIKit)
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        #endif
    }
    static func medium() {
        #if canImport(UIKit)
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        #endif
    }
    static func success() {
        #if canImport(UIKit)
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        #endif
    }
    static func warning() {
        #if canImport(UIKit)
        UINotificationFeedbackGenerator().notificationOccurred(.warning)
        #endif
    }
}

import UIKit
