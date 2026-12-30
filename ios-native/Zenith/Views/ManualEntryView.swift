import SwiftData
import SwiftUI

struct ManualEntryView: View {
    var defaultTrip: Trip? = nil
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Query private var settings: [AppSettings]
    @Query(filter: #Predicate<Trip> { $0.isActive == true }) private var activeTrips: [Trip]
    @Query(sort: \LedgerEntry.date, order: .reverse) private var entries: [LedgerEntry]

    @State private var amountText = ""
    @State private var payee = ""
    @State private var category: LedgerSchema.Category = .food
    @State private var payment: LedgerSchema.Payment = .upi
    @State private var kind: LedgerSchema.Kind = .everyday
    @State private var date = Date()
    @State private var notes = ""
    @State private var location = ""
    @State private var splitCount = 1
    @State private var attachToTrip = false
    @State private var utterance = ""

    private var amount: Decimal { Decimal(string: amountText.filter { $0.isNumber || $0 == "." }) ?? 0 }
    private var you: String { settings.first?.userName.isEmpty == false ? settings.first!.userName : "You" }
    private var trip: Trip? { defaultTrip ?? activeTrips.first }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("₹600 dinner, split with 3", text: $utterance)
                        .textInputAutocapitalization(.never)
                        .accessibilityIdentifier("manual.utterance")
                        .onSubmit { parseUtterance() }
                    Button("Parse") { parseUtterance() }
                        .accessibilityIdentifier("manual.parse")
                } header: {
                    Text("Type it like you’d say it")
                }

                Section("Entry") {
                    TextField("Amount", text: $amountText)
                        .keyboardType(.decimalPad)
                        .font(.title.weight(.bold))
                        .accessibilityIdentifier("manual.amount")
                    TextField("Payee", text: $payee)
                        .accessibilityIdentifier("manual.payee")
                    Picker("Category", selection: $category) {
                        ForEach(LedgerSchema.Category.allCases) { Text($0.rawValue).tag($0) }
                    }
                    Picker("Payment", selection: $payment) {
                        ForEach(LedgerSchema.Payment.allCases) { Text($0.rawValue).tag($0) }
                    }
                    Picker("Kind", selection: $kind) {
                        Text("Everyday").tag(LedgerSchema.Kind.everyday)
                        Text("Travel").tag(LedgerSchema.Kind.travel)
                    }
                    DatePicker("Date", selection: $date, displayedComponents: .date)
                    TextField("Location", text: $location)
                    TextField("Notes", text: $notes, axis: .vertical)
                        .lineLimit(2...4)
                }

                if trip != nil {
                    Section("Trip") {
                        Toggle("Add to \(trip!.name)", isOn: $attachToTrip)
                            .accessibilityIdentifier("manual.attachTrip")
                    }
                }

                Section("Split") {
                    Stepper(splitCount <= 1 ? "Just you" : "Split \(splitCount) ways", value: $splitCount, in: 1...12)
                        .accessibilityIdentifier("manual.split")
                }
            }
            .navigationTitle("Type")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Log it") { log() }
                        .fontWeight(.bold)
                        .disabled(amount <= 0)
                        .accessibilityIdentifier("manual.confirm")
                }
            }
            .onAppear {
                if trip != nil {
                    attachToTrip = true
                    kind = .travel
                }
            }
        }
    }

    private func parseUtterance() {
        let parsed = ExpenseParser.parseVoiceExpense(utterance)
        if let value = parsed.amount { amountText = String(Int(value)) }
        if !parsed.payee.isEmpty { payee = parsed.payee }
        category = CategoryMap.ledger(forParserId: parsed.categoryId)
        if let p = parsed.payment, let method = LedgerSchema.Payment(rawValue: p) { payment = method }
        if let k = LedgerSchema.Kind(rawValue: parsed.kind) { kind = k }
        if let n = parsed.splitPeople { splitCount = n }
        notes = parsed.transcript
        Haptics.light()
    }

    private func splitNames() -> [String] {
        var names = [you]
        if attachToTrip, let trip {
            for name in trip.memberNames where name != you && names.count < splitCount {
                names.append(name)
            }
        }
        var i = names.count + 1
        while names.count < splitCount {
            names.append("Friend \(i)")
            i += 1
        }
        return Array(names.prefix(max(splitCount, 1)))
    }

    private func log() {
        let account = CategoryMap.account(forParserId: nil, payment: payment.rawValue)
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
            location: location,
            account: account.rawValue,
            payment: payment.rawValue,
            kind: kind.rawValue,
            notes: notes,
            originalAmount: original,
            originalCurrency: originalCode,
            trip: targetTrip
        )
        modelContext.insert(entry)
        if splitCount > 1 {
            let people = Settlement.equalShares(total: inr, names: splitNames(), payer: you)
            for person in people {
                modelContext.insert(SplitShare(personName: person.name, shareAmount: person.share, paidAmount: person.paid, entry: entry))
            }
        }
        try? modelContext.save()
        LedgerMath.publishWidget(settings: settings.first, entries: entries + [entry])
        Haptics.success()
        dismiss()
    }
}
