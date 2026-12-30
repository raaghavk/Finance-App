import SwiftData
import SwiftUI

struct TripListView: View {
    @Query(sort: \Trip.startDate, order: .reverse) private var trips: [Trip]
    @State private var showCreate = false

    var body: some View {
        NavigationStack {
            Group {
                if trips.isEmpty {
                    ContentUnavailableView {
                        Label("No trips yet", systemImage: "airplane")
                    } description: {
                        Text("Name a trip, add friends by name, and log in the local currency. No accounts.")
                    } actions: {
                        Button("New trip") { showCreate = true }
                            .accessibilityIdentifier("trips.emptyCreate")
                    }
                } else {
                    List {
                        ForEach(trips) { trip in
                            NavigationLink {
                                TripDetailView(trip: trip)
                            } label: {
                                TripRow(trip: trip)
                            }
                            .accessibilityIdentifier("trips.row.\(trip.name)")
                        }
                    }
                    .listStyle(.insetGrouped)
                }
            }
            .navigationTitle("Trips")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        showCreate = true
                    } label: {
                        Image(systemName: "plus")
                    }
                    .accessibilityIdentifier("trips.create")
                }
            }
            .sheet(isPresented: $showCreate) {
                CreateTripView()
            }
        }
    }
}

struct TripRow: View {
    var trip: Trip
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: trip.isActive ? "airplane.circle.fill" : "airplane.circle")
                .font(.title2)
                .foregroundStyle(Color.accentColor)
            VStack(alignment: .leading, spacing: 2) {
                HStack {
                    Text(trip.name)
                        .font(.headline)
                    if trip.isActive {
                        Text("Active")
                            .font(.caption2.weight(.bold))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Color.accentColor.opacity(0.15), in: Capsule())
                            .foregroundStyle(Color.accentColor)
                    }
                }
                Text("\(Dates.short(trip.startDate)) – \(Dates.short(trip.endDate)) · \(trip.tripCurrency)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Text(Money.format(LedgerMath.tripSpendINR(trip)))
                .font(.subheadline.monospacedDigit())
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 4)
    }
}

struct CreateTripView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Query private var settings: [AppSettings]
    @Query private var trips: [Trip]
    @Query private var rates: [CachedFXRate]

    @State private var name = ""
    @State private var start = Date()
    @State private var end = Calendar.current.date(byAdding: .day, value: 4, to: Date()) ?? Date()
    @State private var budgetText = "20000"
    @State private var currency = "THB"
    @State private var rateText = "2.4"
    @State private var friendText = ""
    @State private var friends: [String] = []

    private var you: String { settings.first?.userName.isEmpty == false ? settings.first!.userName : "You" }
    private var budget: Decimal { Decimal(string: budgetText.filter { $0.isNumber || $0 == "." }) ?? 0 }
    private var rate: Decimal { Decimal(string: rateText.replacingOccurrences(of: ",", with: ".")) ?? 1 }

    var body: some View {
        NavigationStack {
            Form {
                Section("Trip") {
                    TextField("Goa with hostel", text: $name)
                        .accessibilityIdentifier("trip.name")
                    DatePicker("Starts", selection: $start, displayedComponents: .date)
                    DatePicker("Ends", selection: $end, displayedComponents: .date)
                    TextField("Budget (INR)", text: $budgetText)
                        .keyboardType(.decimalPad)
                        .accessibilityIdentifier("trip.budget")
                }
                Section {
                    Picker("Currency", selection: $currency) {
                        ForEach(CurrencyBook.all.filter { $0.code != "INR" }) { info in
                            Text("\(info.flag) \(info.code)").tag(info.code)
                        }
                    }
                    .onChange(of: currency) { _, code in
                        rateText = cachedOrStarter(code)
                    }
                    HStack {
                        Text("1 \(currency) =")
                        TextField("rate", text: $rateText)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .accessibilityIdentifier("trip.rate")
                        Text("INR")
                            .foregroundStyle(.secondary)
                    }
                    Text("Manual rate, remembered on this iPhone. No live FX fetch.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                } header: {
                    Text("Money")
                }
                Section("Friends") {
                    ForEach(friends, id: \.self) { friend in
                        Text(friend)
                    }
                    .onDelete { friends.remove(atOffsets: $0) }
                    HStack {
                        TextField("Add by name", text: $friendText)
                            .textContentType(.givenName)
                            .accessibilityIdentifier("trip.friend")
                            .onSubmit { addFriend() }
                        Button("Add", action: addFriend)
                            .accessibilityIdentifier("trip.addFriend")
                    }
                    Text("You’ll be included as \(you). No accounts.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("New trip")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Create") { create() }
                        .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty || budget <= 0)
                        .accessibilityIdentifier("trip.createConfirm")
                }
            }
            .onAppear { rateText = cachedOrStarter(currency) }
        }
    }

    private func cachedOrStarter(_ code: String) -> String {
        let key = CurrencyMath.pairKey(from: code, to: "INR")
        if let cached = rates.first(where: { $0.pair == key }) {
            return NSDecimalNumber(decimal: cached.rate).stringValue
        }
        return NSDecimalNumber(decimal: CurrencyBook.info(code).starterINR).stringValue
    }

    private func addFriend() {
        let trimmed = friendText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed.caseInsensitiveCompare(you) != .orderedSame else { return }
        if !friends.contains(where: { $0.caseInsensitiveCompare(trimmed) == .orderedSame }) {
            friends.append(trimmed)
        }
        friendText = ""
        Haptics.light()
    }

    private func create() {
        for trip in trips where trip.isActive { trip.isActive = false }
        let trip = Trip(
            name: name.trimmingCharacters(in: .whitespacesAndNewlines),
            startDate: start,
            endDate: end,
            budgetINR: budget,
            tripCurrency: currency,
            fxRate: rate,
            isActive: true
        )
        modelContext.insert(trip)
        modelContext.insert(TripMember(name: you, isOwner: true, trip: trip))
        for friend in friends {
            modelContext.insert(TripMember(name: friend, isOwner: false, trip: trip))
        }
        let key = CurrencyMath.pairKey(from: currency, to: "INR")
        if let existing = rates.first(where: { $0.pair == key }) {
            existing.rate = rate
            existing.updatedAt = .now
        } else {
            modelContext.insert(CachedFXRate(from: currency, to: "INR", rate: rate))
        }
        try? modelContext.save()
        Haptics.success()
        dismiss()
    }
}

struct TripDetailView: View {
    @Bindable var trip: Trip
    @Environment(\.modelContext) private var modelContext
    @Query private var settings: [AppSettings]
    @Query private var allTrips: [Trip]

    @State private var showAdd = false
    @State private var showSettlement = false
    @State private var showRecap = false
    @State private var rateText: String = ""

    private var spend: Decimal { LedgerMath.tripSpendINR(trip) }
    private var daily: Decimal { LedgerMath.dailyLeftINR(trip) }
    private var you: String { settings.first?.userName.isEmpty == false ? settings.first!.userName : "You" }

    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 10) {
                    AmountText(value: daily, size: 40)
                    Text("left per day · \(LedgerMath.remainingDays(trip)) days")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    ProgressView(value: progress)
                        .tint(progress >= 1 ? .red : .accentColor)
                    HStack {
                        Text(Money.format(spend))
                        Spacer()
                        Text(Money.format(trip.budgetINR) + " budget")
                    }
                    .font(.caption)
                    .foregroundStyle(.secondary)
                }
                .padding(.vertical, 6)
                .accessibilityIdentifier("trip.dailyLeft")
            }

            Section {
                HStack(spacing: 10) {
                    Button {
                        showAdd = true
                    } label: {
                        Text("Add")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .accessibilityIdentifier("trip.addExpense")
                    Button {
                        showSettlement = true
                    } label: {
                        Text("Settle")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    .accessibilityIdentifier("trip.settle")
                    Button {
                        showRecap = true
                    } label: {
                        Text("Recap")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    .accessibilityIdentifier("trip.recap")
                }
                .font(.subheadline.weight(.semibold))
            }

            Section("Rate") {
                HStack {
                    Text("1 \(trip.tripCurrency) =")
                    TextField("rate", text: $rateText)
                        .keyboardType(.decimalPad)
                        .multilineTextAlignment(.trailing)
                        .onSubmit { saveRate() }
                    Text("INR")
                        .foregroundStyle(.secondary)
                    Button("Save", action: saveRate)
                        .font(.subheadline.weight(.semibold))
                }
            }

            Section("People") {
                ForEach(trip.members) { member in
                    Label(member.name, systemImage: member.isOwner ? "star.fill" : "person")
                }
            }

            Section("Expenses") {
                if trip.entries.isEmpty {
                    Text("Nothing logged on this trip yet.")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(trip.entries.sorted { $0.date > $1.date }) { entry in
                        EntryRow(entry: entry)
                    }
                    .onDelete(perform: deleteEntries)
                }
            }

        }
        .navigationTitle(trip.name)
        .toolbar(.hidden, for: .tabBar)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button(trip.isActive ? "Active" : "Make active") {
                    activate()
                }
                .disabled(trip.isActive)
                .accessibilityIdentifier("trip.activate")
            }
        }
        .sheet(isPresented: $showAdd) {
            ManualEntryView(defaultTrip: trip)
        }
        .sheet(isPresented: $showSettlement) {
            SettlementView(trip: trip, you: you)
        }
        .sheet(isPresented: $showRecap) {
            RecapView(trip: trip)
        }
        .onAppear {
            rateText = NSDecimalNumber(decimal: trip.fxRate).stringValue
        }
    }

    private var progress: Double {
        guard trip.budgetINR > 0 else { return 0 }
        return min(NSDecimalNumber(decimal: spend / trip.budgetINR).doubleValue, 1)
    }

    private func saveRate() {
        let value = Decimal(string: rateText.replacingOccurrences(of: ",", with: ".")) ?? trip.fxRate
        trip.fxRate = value
        try? modelContext.save()
        Haptics.light()
    }

    private func activate() {
        for other in allTrips { other.isActive = false }
        trip.isActive = true
        try? modelContext.save()
        Haptics.success()
    }

    private func deleteEntries(at offsets: IndexSet) {
        let sorted = trip.entries.sorted { $0.date > $1.date }
        for index in offsets {
            modelContext.delete(sorted[index])
        }
        try? modelContext.save()
    }
}

struct SettlementView: View {
    var trip: Trip
    var you: String
    @Environment(\.dismiss) private var dismiss

    private var people: [SplitPerson] {
        var paid: [String: Decimal] = [:]
        var share: [String: Decimal] = [:]
        for name in trip.memberNames {
            paid[name] = 0
            share[name] = 0
        }
        for entry in trip.entries {
            if entry.splits.isEmpty {
                let names = trip.memberNames.isEmpty ? [you] : trip.memberNames
                let equal = Settlement.equalShares(total: entry.amount, names: names, payer: you)
                for person in equal {
                    paid[person.name, default: 0] += person.paid
                    share[person.name, default: 0] += person.share
                }
            } else {
                for split in entry.splits {
                    paid[split.personName, default: 0] += split.paidAmount
                    share[split.personName, default: 0] += split.shareAmount
                }
            }
        }
        let names = Set(paid.keys).union(share.keys).sorted()
        return names.map { SplitPerson(name: $0, paid: paid[$0] ?? 0, share: share[$0] ?? 0) }
    }

    private var transfers: [Transfer] { Settlement.minimize(people) }

    var body: some View {
        NavigationStack {
            List {
                Section("Net") {
                    ForEach(people, id: \.name) { person in
                        let net = person.paid - person.share
                        HStack {
                            Text(person.name)
                            Spacer()
                            Text(net == 0 ? "even" : (net > 0 ? "is owed \(Money.format(net, precise: true))" : "owes \(Money.format(-net, precise: true))"))
                                .foregroundStyle(net == 0 ? .secondary : (net > 0 ? Color.green : Color.primary))
                        }
                    }
                }
                Section("Who pays whom") {
                    if transfers.isEmpty {
                        Text("All square.")
                            .foregroundStyle(.secondary)
                            .accessibilityIdentifier("settle.square")
                    } else {
                        ForEach(transfers) { transfer in
                            Label {
                                Text("\(transfer.from) → \(transfer.to)")
                            } icon: {
                                Image(systemName: "arrow.right.circle.fill")
                                    .foregroundStyle(Color.accentColor)
                            }
                            .badge(Money.format(transfer.amount, precise: true))
                            .accessibilityIdentifier("settle.row")
                        }
                    }
                }
            }
            .navigationTitle("Settle")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Done") { dismiss() } }
            }
        }
        .presentationDetents([.medium, .large])
    }
}
