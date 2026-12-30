import Foundation
import SwiftData

/// Ledger fields stay compatible with the Notion-shaped schema (Amount, Date,
/// Category, Payee, Location, Account, Payment, Kind, Notes) plus a trip
/// reference. Nothing here talks to a network.
@Model
final class LedgerEntry {
    var id: UUID
    var amount: Decimal
    var date: Date
    var category: String
    var payee: String
    var location: String
    var account: String
    var payment: String
    var kind: String
    var notes: String
    var originalAmount: Decimal?
    var originalCurrency: String?
    var createdAt: Date
    var trip: Trip?
    @Relationship(deleteRule: .cascade, inverse: \SplitShare.entry)
    var splits: [SplitShare]

    init(
        amount: Decimal,
        date: Date = .now,
        category: String = LedgerSchema.Category.other.rawValue,
        payee: String = "",
        location: String = "",
        account: String = LedgerSchema.Account.cash.rawValue,
        payment: String = LedgerSchema.Payment.cash.rawValue,
        kind: String = LedgerSchema.Kind.everyday.rawValue,
        notes: String = "",
        originalAmount: Decimal? = nil,
        originalCurrency: String? = nil,
        trip: Trip? = nil
    ) {
        self.id = UUID()
        self.amount = amount
        self.date = date
        self.category = category
        self.payee = payee
        self.location = location
        self.account = account
        self.payment = payment
        self.kind = kind
        self.notes = notes
        self.originalAmount = originalAmount
        self.originalCurrency = originalCurrency
        self.createdAt = .now
        self.trip = trip
        self.splits = []
    }
}

@Model
final class SplitShare {
    var personName: String
    var shareAmount: Decimal
    var paidAmount: Decimal
    var entry: LedgerEntry?

    init(personName: String, shareAmount: Decimal, paidAmount: Decimal = 0, entry: LedgerEntry? = nil) {
        self.personName = personName
        self.shareAmount = shareAmount
        self.paidAmount = paidAmount
        self.entry = entry
    }
}

@Model
final class Trip {
    var id: UUID
    var name: String
    var startDate: Date
    var endDate: Date
    var budgetINR: Decimal
    var homeCurrency: String
    var tripCurrency: String
    var fxRate: Decimal
    var isActive: Bool
    var createdAt: Date
    @Relationship(deleteRule: .cascade, inverse: \TripMember.trip)
    var members: [TripMember]
    @Relationship(deleteRule: .nullify, inverse: \LedgerEntry.trip)
    var entries: [LedgerEntry]

    init(
        name: String,
        startDate: Date,
        endDate: Date,
        budgetINR: Decimal,
        tripCurrency: String,
        fxRate: Decimal,
        isActive: Bool = false
    ) {
        self.id = UUID()
        self.name = name
        self.startDate = startDate
        self.endDate = endDate
        self.budgetINR = budgetINR
        self.homeCurrency = "INR"
        self.tripCurrency = tripCurrency
        self.fxRate = fxRate
        self.isActive = isActive
        self.createdAt = .now
        self.members = []
        self.entries = []
    }
}

@Model
final class TripMember {
    var name: String
    var isOwner: Bool
    var trip: Trip?

    init(name: String, isOwner: Bool = false, trip: Trip? = nil) {
        self.name = name
        self.isOwner = isOwner
        self.trip = trip
    }
}

@Model
final class AppSettings {
    var userName: String
    var monthlyAllowance: Decimal
    var onboardingComplete: Bool
    var speechLocaleIdentifier: String
    var createdAt: Date

    init(userName: String = "", monthlyAllowance: Decimal = 0) {
        self.userName = userName
        self.monthlyAllowance = monthlyAllowance
        self.onboardingComplete = false
        self.speechLocaleIdentifier = "en-IN"
        self.createdAt = .now
    }
}

@Model
final class CachedFXRate {
    var pair: String
    var rate: Decimal
    var updatedAt: Date

    init(from: String, to: String, rate: Decimal) {
        self.pair = "\(from.uppercased())-\(to.uppercased())"
        self.rate = rate
        self.updatedAt = .now
    }
}

enum LedgerSchema {
    enum Category: String, CaseIterable, Identifiable {
        case food = "Food"
        case transport = "Transport"
        case shopping = "Shopping"
        case bills = "Bills"
        case health = "Health"
        case entertainment = "Entertainment"
        case travel = "Travel"
        case stay = "Stay"
        case subscriptions = "Subscriptions"
        case other = "Other"
        var id: String { rawValue }
        var symbol: String {
            switch self {
            case .food: return "fork.knife"
            case .transport: return "bus.fill"
            case .shopping: return "bag.fill"
            case .bills: return "bolt.fill"
            case .health: return "cross.case.fill"
            case .entertainment: return "film.fill"
            case .travel: return "airplane"
            case .stay: return "bed.double.fill"
            case .subscriptions: return "repeat"
            case .other: return "ellipsis.circle.fill"
            }
        }
    }

    enum Kind: String, CaseIterable {
        case everyday = "Everyday"
        case travel = "Travel"
    }

    enum Payment: String, CaseIterable, Identifiable {
        case upi = "UPI"
        case card = "Card"
        case cash = "Cash"
        case other = "Other"
        var id: String { rawValue }
        var symbol: String {
            switch self {
            case .upi: return "qrcode"
            case .card: return "creditcard.fill"
            case .cash: return "banknote.fill"
            case .other: return "ellipsis"
            }
        }
    }

    enum Account: String, CaseIterable, Identifiable {
        case cash = "Cash"
        case idfc = "IDFC (UPI/debit)"
        case kamlesh = "Kamlesh UPI"
        var id: String { rawValue }
    }
}

enum CategoryMap {
    static let parserToLedger: [String: LedgerSchema.Category] = [
        "fuel": .transport, "auto": .transport, "cab": .transport, "metro": .transport,
        "chai": .food, "tiffin": .food, "dining": .food, "kirana": .food,
        "rent": .bills, "broadband": .bills, "electricity": .bills, "lpg": .bills,
        "health": .health, "shopping": .shopping, "entertainment": .entertainment,
        "puja": .other, "travel": .travel
    ]

    static func ledger(forParserId id: String?) -> LedgerSchema.Category {
        guard let id else { return .other }
        return parserToLedger[id] ?? .other
    }

    static func account(forParserId id: String?, payment: String?) -> LedgerSchema.Account {
        if id == "cash" || payment == "Cash" { return .cash }
        if id == "card" || payment == "Card" { return .idfc }
        if id == "bank" || id == "idfc" || payment == "UPI" { return .idfc }
        return .cash
    }
}
