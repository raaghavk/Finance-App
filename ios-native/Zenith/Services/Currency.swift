import Foundation

struct CurrencyInfo: Identifiable, Hashable {
    var code: String
    var name: String
    var flag: String
    /// Starter rate: 1 unit of this currency in INR. User-editable, then cached.
    var starterINR: Decimal
    var id: String { code }
}

enum CurrencyBook {
    static let inr = CurrencyInfo(code: "INR", name: "Indian Rupee", flag: "🇮🇳", starterINR: 1)

    static let all: [CurrencyInfo] = [
        inr,
        CurrencyInfo(code: "USD", name: "US Dollar", flag: "🇺🇸", starterINR: 83),
        CurrencyInfo(code: "EUR", name: "Euro", flag: "🇪🇺", starterINR: 90),
        CurrencyInfo(code: "GBP", name: "Pound", flag: "🇬🇧", starterINR: 105),
        CurrencyInfo(code: "AED", name: "UAE Dirham", flag: "🇦🇪", starterINR: 23),
        CurrencyInfo(code: "THB", name: "Thai Baht", flag: "🇹🇭", starterINR: 2.4),
        CurrencyInfo(code: "VND", name: "Vietnamese Dong", flag: "🇻🇳", starterINR: 0.0034),
        CurrencyInfo(code: "SGD", name: "Singapore Dollar", flag: "🇸🇬", starterINR: 62),
        CurrencyInfo(code: "MYR", name: "Malaysian Ringgit", flag: "🇲🇾", starterINR: 19),
        CurrencyInfo(code: "JPY", name: "Yen", flag: "🇯🇵", starterINR: 0.56),
        CurrencyInfo(code: "NPR", name: "Nepalese Rupee", flag: "🇳🇵", starterINR: 0.63),
        CurrencyInfo(code: "IDR", name: "Rupiah", flag: "🇮🇩", starterINR: 0.0052),
        CurrencyInfo(code: "LKR", name: "Sri Lankan Rupee", flag: "🇱🇰", starterINR: 0.28)
    ]

    static func info(_ code: String) -> CurrencyInfo {
        all.first { $0.code == code.uppercased() } ?? CurrencyInfo(code: code.uppercased(), name: code, flag: "💱", starterINR: 1)
    }
}

enum CurrencyMath {
    /// `amount` in `tripCurrency` × `rate` (INR per 1 trip unit) → INR.
    static func toINR(amount: Decimal, rate: Decimal) -> Decimal {
        Settlement.roundMoney(amount * rate, scale: 2)
    }

    static func fromINR(amountINR: Decimal, rate: Decimal) -> Decimal {
        guard rate != 0 else { return 0 }
        return Settlement.roundMoney(amountINR / rate, scale: 2)
    }

    static func pairKey(from: String, to: String) -> String {
        "\(from.uppercased())-\(to.uppercased())"
    }
}
