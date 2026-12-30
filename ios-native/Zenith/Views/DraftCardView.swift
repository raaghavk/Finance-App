import SwiftData
import SwiftUI

struct DraftCardView: View {
    var parsed: ParsedExpense
    var onLogged: () -> Void = {}

    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Query private var settings: [AppSettings]
    @Query(filter: #Predicate<Trip> { $0.isActive == true }) private var activeTrips: [Trip]
    @Query(sort: \LedgerEntry.date, order: .reverse) private var entries: [LedgerEntry]

    @State private var amountText: String
    @State private var payee: String
    @State private var category: LedgerSchema.Category
    @State private var payment: LedgerSchema.Payment
    @State private var kind: LedgerSchema.Kind
    @State private var splitCount: Int
    @State private var attachToTrip: Bool

    init(parsed: ParsedExpense, onLogged: @escaping () -> Void = {}) {
        self.parsed = parsed
        self.onLogged = onLogged
        _amountText = State(initialValue: parsed.amount.map { String(Int($0)) } ?? "")
        _payee = State(initialValue: parsed.payee)
        _category = State(initialValue: CategoryMap.ledger(forParserId: parsed.categoryId))
        _payment = State(initialValue: LedgerSchema.Payment(rawValue: parsed.payment ?? "") ?? .cash)
        _kind = State(initialValue: LedgerSchema.Kind(rawValue: parsed.kind) ?? .everyday)
        _splitCount = State(initialValue: parsed.splitPeople ?? 1)
        _attachToTrip = State(initialValue: false)
    }

    private var amount: Decimal { Decimal(string: amountText.filter { $0.isNumber || $0 == "." }) ?? 0 }
    private var trip: Trip? { activeTrips.first }
    private var you: String { settings.first?.userName.isEmpty == false ? settings.first!.userName : "You" }

    var body: some View {
        NavigationStack {
            Form {
                Section("Draft") {
                    HStack {
                        Text("₹")
                            .font(.title.weight(.bold))
                            .foregroundStyle(.secondary)
                        TextField("0", text: $amountText)
                            .font(.system(size: 36, weight: .bold, design: .rounded))
                            .keyboardType(.decimalPad)
                            .accessibilityIdentifier("draft.amount")
                    }
                    TextField("Payee", text: $payee)
                        .accessibilityIdentifier("draft.payee")
                    Picker("Category", selection: $category) {
                        ForEach(LedgerSchema.Category.allCases) { cat in
                            Text(cat.rawValue).tag(cat)
                        }
                    }
                    Picker("Payment", selection: $payment) {
                        ForEach(LedgerSchema.Payment.allCases) { p in
                            Text(p.rawValue).tag(p)
                        }
                    }
                    Picker("Kind", selection: $kind) {
                        Text("Everyday").tag(LedgerSchema.Kind.everyday)
                        Text("Travel").tag(LedgerSchema.Kind.travel)
                    }
                }

                if trip != nil {
                    Section("Trip") {
                        Toggle("Add to \(trip!.name)", isOn: $attachToTrip)
                            .accessibilityIdentifier("draft.attachTrip")
                    }
                }

                Section("Split") {
                    Stepper(splitCount <= 1 ? "Just you" : "Split \(splitCount) ways", value: $splitCount, in: 1...12)
                        .accessibilityIdentifier("draft.split")
                    if splitCount > 1 {
                        Text(splitPreview)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }

                if !parsed.transcript.isEmpty {
                    Section("Heard") {
                        Text(parsed.transcript)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .navigationTitle("Confirm")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Log it") { log() }
                        .fontWeight(.bold)
                        .disabled(amount <= 0)
                        .accessibilityIdentifier("draft.confirm")
                }
            }
            .onAppear {
                if trip != nil { attachToTrip = true; kind = .travel }
            }
        }
    }

    private var splitPreview: String {
        let names = splitNames()
        let share = amount > 0 ? Settlement.roundMoney(amount / Decimal(names.count), scale: 2) : 0
        return names.map { "\($0) \(Money.format(share, precise: true))" }.joined(separator: " · ")
    }

    private func splitNames() -> [String] {
        var names = [you]
        if attachToTrip, let trip {
            for name in trip.memberNames where name != you && names.count < splitCount {
                names.append(name)
            }
        }
        for extra in parsed.splitNames where !names.contains(extra) && names.count < splitCount {
            names.append(extra)
        }
        var i = names.count + 1
        while names.count < splitCount {
            names.append("Friend \(i)")
            i += 1
        }
        return Array(names.prefix(splitCount))
    }

    private func log() {
        let account = CategoryMap.account(forParserId: parsed.accountId, payment: payment.rawValue)
        let date = Dates.parseISO(parsed.date)
        let targetTrip = attachToTrip ? trip : nil
        var inr = amount
        var original: Decimal? = nil
        var originalCode: String? = nil
        if let targetTrip, targetTrip.tripCurrency != "INR" {
            original = amount
            originalCode = targetTrip.tripCurrency
            inr = CurrencyMath.toINR(amount: amount, rate: targetTrip.fxRate)
        }
        let entry = LedgerEntry(
            amount: inr,
            date: date,
            category: category.rawValue,
            payee: payee,
            location: parsed.location,
            account: account.rawValue,
            payment: payment.rawValue,
            kind: kind.rawValue,
            notes: parsed.notes,
            originalAmount: original,
            originalCurrency: originalCode,
            trip: targetTrip
        )
        modelContext.insert(entry)
        if splitCount > 1 {
            let people = Settlement.equalShares(total: inr, names: splitNames(), payer: you)
            for person in people {
                let share = SplitShare(personName: person.name, shareAmount: person.share, paidAmount: person.paid, entry: entry)
                modelContext.insert(share)
            }
        }
        try? modelContext.save()
        LedgerMath.publishWidget(settings: settings.first, entries: entries + [entry])
        Haptics.success()
        onLogged()
        dismiss()
    }
}
