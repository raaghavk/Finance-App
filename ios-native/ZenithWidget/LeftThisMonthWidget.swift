import SwiftUI
import WidgetKit

struct LeftEntry: TimelineEntry {
    let date: Date
    let left: Double
    let allowance: Double
    let month: String
    let name: String
}

struct LeftProvider: TimelineProvider {
    func placeholder(in context: Context) -> LeftEntry {
        LeftEntry(date: .now, left: 12400, allowance: 25000, month: "December", name: "You")
    }

    func getSnapshot(in context: Context, completion: @escaping (LeftEntry) -> Void) {
        completion(current())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<LeftEntry>) -> Void) {
        let entry = current()
        let next = Calendar.current.date(byAdding: .hour, value: 1, to: Date()) ?? Date()
        completion(Timeline(entries: [entry], policy: .after(next)))
    }

    private func current() -> LeftEntry {
        let snap = WidgetBridge.snapshot()
        return LeftEntry(date: .now, left: snap.left, allowance: snap.allowance, month: snap.month, name: snap.name)
    }
}

struct LeftThisMonthView: View {
    var entry: LeftEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(entry.month.uppercased())
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.secondary)
                .lineLimit(1)
            Text(formatted(entry.left))
                .font(.system(size: family == .systemSmall ? 28 : 36, weight: .bold, design: .rounded))
                .minimumScaleFactor(0.6)
                .lineLimit(1)
            Text("left this month")
                .font(.caption)
                .foregroundStyle(.secondary)
            if family != .systemSmall {
                ProgressView(value: progress)
                    .tint(progress >= 1 ? .red : Color.accentColor)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .containerBackground(for: .widget) {
            Color(uiColor: .systemBackground)
        }
    }

    private var progress: Double {
        guard entry.allowance > 0 else { return 0 }
        return min(max((entry.allowance - entry.left) / entry.allowance, 0), 1)
    }

    private func formatted(_ value: Double) -> String {
        let f = NumberFormatter()
        f.numberStyle = .currency
        f.currencyCode = "INR"
        f.currencySymbol = "₹"
        f.locale = Locale(identifier: "en_IN")
        f.maximumFractionDigits = 0
        return f.string(from: NSNumber(value: value)) ?? "₹\(Int(value))"
    }
}

struct LeftThisMonthWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "LeftThisMonth", provider: LeftProvider()) { entry in
            LeftThisMonthView(entry: entry)
        }
        .configurationDisplayName("Left this month")
        .description("How much of your allowance is still unspent.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

@main
struct ZenithWidgetBundle: WidgetBundle {
    var body: some Widget {
        LeftThisMonthWidget()
    }
}
