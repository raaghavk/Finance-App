import Foundation

struct SplitPerson: Equatable {
    var name: String
    var paid: Decimal
    var share: Decimal
}

struct Transfer: Equatable, Identifiable {
    var id: String { "\(from)->\(to)-\(amount)" }
    var from: String
    var to: String
    var amount: Decimal
}

enum Settlement {
    /// Minimise who-owes-whom. Positive net = is owed (creditor).
    static func minimize(_ people: [SplitPerson], scale: Int = 2) -> [Transfer] {
        var nets: [(name: String, net: Decimal)] = people.map { person in
            (person.name, roundMoney(person.paid - person.share, scale: scale))
        }.filter { $0.net != 0 }

        var creditors = nets.filter { $0.net > 0 }.sorted { $0.net > $1.net }
        var debtors = nets.filter { $0.net < 0 }.sorted { $0.net < $1.net }
        var transfers: [Transfer] = []

        var i = 0
        var j = 0
        while i < debtors.count && j < creditors.count {
            let owe = -debtors[i].net
            let due = creditors[j].net
            let take = min(owe, due)
            if take > 0 {
                transfers.append(Transfer(from: debtors[i].name, to: creditors[j].name, amount: take))
            }
            debtors[i].net += take
            creditors[j].net -= take
            if abs(NSDecimalNumber(decimal: debtors[i].net).doubleValue) < 0.005 { i += 1 }
            if abs(NSDecimalNumber(decimal: creditors[j].net).doubleValue) < 0.005 { j += 1 }
        }
        return transfers
    }

    static func equalShares(total: Decimal, names: [String], payer: String) -> [SplitPerson] {
        guard !names.isEmpty else { return [] }
        let n = Decimal(names.count)
        let share = roundMoney(total / n, scale: 2)
        var people = names.map { SplitPerson(name: $0, paid: $0 == payer ? total : 0, share: share) }
        let assigned = people.reduce(Decimal(0)) { $0 + $1.share }
        if let idx = people.firstIndex(where: { $0.name == payer }) ?? people.indices.first {
            people[idx].share += (total - assigned)
        }
        return people
    }

    static func roundMoney(_ value: Decimal, scale: Int) -> Decimal {
        var v = value
        var result = Decimal()
        NSDecimalRound(&result, &v, scale, .plain)
        return result
    }
}
