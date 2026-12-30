import SwiftData
import SwiftUI

struct RecapView: View {
    var trip: Trip
    @Environment(\.dismiss) private var dismiss

    private var card: RecapCard { RecapCard(trip: trip) }

    var body: some View {
        NavigationStack {
            ScrollView {
                RecapPoster(model: card)
                    .padding()
            }
            .background(Color(uiColor: .systemGroupedBackground))
            .navigationTitle("Recap")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Done") { dismiss() } }
                ToolbarItem(placement: .primaryAction) {
                    if let image = render() {
                        ShareLink(
                            item: Image(uiImage: image),
                            preview: SharePreview(trip.name, image: Image(uiImage: image))
                        ) {
                            Label("Share", systemImage: "square.and.arrow.up")
                        }
                        .accessibilityIdentifier("recap.share")
                    }
                }
            }
        }
    }

    @MainActor
    private func render() -> UIImage? {
        let renderer = ImageRenderer(content: RecapPoster(model: card).frame(width: 390))
        renderer.scale = 3
        return renderer.uiImage
    }
}

struct RecapCard {
    var title: String
    var dates: String
    var totalINR: Decimal
    var currency: String
    var top: [(String, Decimal)]
    var perPerson: [(String, Decimal)]

    init(trip: Trip) {
        title = trip.name
        dates = "\(Dates.short(trip.startDate)) – \(Dates.short(trip.endDate))"
        totalINR = LedgerMath.tripSpendINR(trip)
        currency = trip.tripCurrency
        top = Array(LedgerMath.totalsByCategory(trip.entries).prefix(3))
        var spent: [String: Decimal] = [:]
        for name in trip.memberNames { spent[name] = 0 }
        for entry in trip.entries {
            if entry.splits.isEmpty {
                let names = trip.memberNames
                guard !names.isEmpty else { continue }
                let share = Settlement.roundMoney(entry.amount / Decimal(names.count), scale: 2)
                for name in names { spent[name, default: 0] += share }
            } else {
                for split in entry.splits {
                    spent[split.personName, default: 0] += split.shareAmount
                }
            }
        }
        perPerson = spent.map { ($0.key, $0.value) }.sorted { $0.1 > $1.1 }
    }
}

struct RecapPoster: View {
    var model: RecapCard

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("ZENITH")
                        .font(.caption.weight(.bold))
                        .tracking(1.4)
                        .foregroundStyle(.white.opacity(0.7))
                    Text(model.title)
                        .font(.title.bold())
                        .foregroundStyle(.white)
                    Text(model.dates)
                        .font(.subheadline)
                        .foregroundStyle(.white.opacity(0.8))
                }
                Spacer()
                Image(systemName: "airplane")
                    .font(.title)
                    .foregroundStyle(.white.opacity(0.9))
            }
            VStack(alignment: .leading, spacing: 4) {
                Text("Total")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.7))
                Text(Money.format(model.totalINR))
                    .font(.system(size: 40, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
            }
            if !model.top.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Top categories")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.white.opacity(0.7))
                    ForEach(model.top, id: \.0) { row in
                        HStack {
                            Text(row.0)
                            Spacer()
                            Text(Money.format(row.1))
                                .monospacedDigit()
                        }
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white)
                    }
                }
            }
            if !model.perPerson.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Per person")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.white.opacity(0.7))
                    ForEach(model.perPerson, id: \.0) { row in
                        HStack {
                            Text(row.0)
                            Spacer()
                            Text(Money.format(row.1, precise: true))
                                .monospacedDigit()
                        }
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white)
                    }
                }
            }
        }
        .padding(24)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .fill(Color.accentColor.gradient)
        )
        .accessibilityIdentifier("recap.poster")
    }
}
