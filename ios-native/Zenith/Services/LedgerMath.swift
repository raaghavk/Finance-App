import Foundation
import SwiftData
import WidgetKit

enum LedgerMath {
    static func monthSpend(entries: [LedgerEntry], in month: Date = .now, calendar: Calendar = .current) -> Decimal {
        entries.reduce(into: Decimal(0)) { sum, entry in
            guard Dates.isSameMonth(entry.date, month, calendar: calendar) else { return }
            sum += entry.amount
        }
    }

    static func leftover(allowance: Decimal, spent: Decimal) -> Decimal {
        allowance - spent
    }

    static func categoryBreakdown(entries: [LedgerEntry], in month: Date = .now) -> [(category: String, total: Decimal)] {
        totalsByCategory(entries.filter { Dates.isSameMonth($0.date, month) })
    }

    static func totalsByCategory(_ entries: [LedgerEntry]) -> [(category: String, total: Decimal)] {
        var buckets: [String: Decimal] = [:]
        for entry in entries {
            buckets[entry.category, default: 0] += entry.amount
        }
        return buckets.map { ($0.key, $0.value) }.sorted { $0.total > $1.total }
    }

    static func tripSpendINR(_ trip: Trip) -> Decimal {
        trip.entries.reduce(0) { $0 + $1.amount }
    }

    static func tripDayCount(_ trip: Trip, calendar: Calendar = .current) -> Int {
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: trip.startDate), to: calendar.startOfDay(for: trip.endDate)).day ?? 0
        return max(days + 1, 1)
    }

    static func remainingDays(_ trip: Trip, now: Date = .now, calendar: Calendar = .current) -> Int {
        let left = calendar.dateComponents([.day], from: calendar.startOfDay(for: now), to: calendar.startOfDay(for: trip.endDate)).day ?? 0
        return max(left + 1, 1)
    }

    static func dailyLeftINR(_ trip: Trip, now: Date = .now) -> Decimal {
        let remainingBudget = trip.budgetINR - tripSpendINR(trip)
        let days = remainingDays(trip, now: now)
        return Settlement.roundMoney(remainingBudget / Decimal(days), scale: 0)
    }

    static func todaySpendINR(_ trip: Trip, now: Date = .now, calendar: Calendar = .current) -> Decimal {
        trip.entries.reduce(into: Decimal(0)) { sum, entry in
            if calendar.isDate(entry.date, inSameDayAs: now) { sum += entry.amount }
        }
    }

    static func publishWidget(settings: AppSettings?, entries: [LedgerEntry]) {
        let allowance = settings?.monthlyAllowance ?? 0
        let spent = monthSpend(entries: entries)
        WidgetBridge.publish(
            left: leftover(allowance: allowance, spent: spent),
            allowance: allowance,
            monthLabel: Dates.monthTitle(),
            userName: settings?.userName ?? "You"
        )
        WidgetCenter.shared.reloadAllTimelines()
    }
}

extension Trip {
    var memberNames: [String] {
        members.sorted { a, b in
            if a.isOwner != b.isOwner { return a.isOwner }
            return a.name < b.name
        }.map(\.name)
    }
}
