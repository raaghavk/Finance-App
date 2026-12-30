import SwiftData
import SwiftUI

struct HomeView: View {
    @Binding var tab: AppTab
    @Environment(\.modelContext) private var modelContext
    @Query private var settings: [AppSettings]
    @Query(sort: \LedgerEntry.date, order: .reverse) private var entries: [LedgerEntry]
    @Query(filter: #Predicate<Trip> { $0.isActive == true }, sort: \Trip.createdAt, order: .reverse)
    private var activeTrips: [Trip]

    @State private var showVoice = false
    @State private var showManual = false
    @State private var showSettings = false
    @State private var draft: ParsedExpense?
    @State private var listeningPulse = false

    private var current: AppSettings? { settings.first }
    private var allowance: Decimal { current?.monthlyAllowance ?? 0 }
    private var spent: Decimal { LedgerMath.monthSpend(entries: entries) }
    private var left: Decimal { LedgerMath.leftover(allowance: allowance, spent: spent) }
    private var breakdown: [(category: String, total: Decimal)] {
        Array(LedgerMath.categoryBreakdown(entries: entries).prefix(4))
    }
    private var recent: [LedgerEntry] { Array(entries.prefix(6)) }
    private var activeTrip: Trip? { activeTrips.first }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    leftoverCard
                    if let trip = activeTrip {
                        ActiveTripBanner(trip: trip) { tab = .trips }
                    }
                    if !breakdown.isEmpty {
                        categoryCard
                    }
                    recentCard
                }
                .padding(.horizontal, 20)
                .padding(.top, 8)
                .padding(.bottom, 120)
            }
            .background(Color(uiColor: .systemGroupedBackground))
            .navigationTitle("Home")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showSettings = true } label: {
                        Image(systemName: "person.crop.circle")
                    }
                    .accessibilityLabel("You")
                    .accessibilityIdentifier("home.settings")
                }
            }
            .safeAreaInset(edge: .bottom) {
                micBar
            }
        }
        .sheet(isPresented: $showVoice) {
            VoiceSheet(draft: $draft)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $showManual) {
            ManualEntryView()
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
        }
        .sheet(item: $draft) { parsed in
            DraftCardView(parsed: parsed) { showVoice = false }
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $showSettings) {
            SettingsView()
        }
        .onChange(of: draft?.transcript) { _, _ in
            if draft != nil { showVoice = false }
        }
    }

    private var leftoverCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(Dates.monthTitle().uppercased())
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
                .tracking(0.8)
            AmountText(value: left, size: 56, color: left < 0 ? .red : .primary)
                .accessibilityIdentifier("home.leftover")
            Text(left < 0 ? "over a \(Money.format(allowance)) allowance" : "left of \(Money.format(allowance))")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            GeometryReader { geo in
                let pct = allowance > 0 ? min(max(NSDecimalNumber(decimal: spent / allowance).doubleValue, 0), 1) : 0
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.secondary.opacity(0.15))
                    Capsule()
                        .fill(pct >= 1 ? Color.red : Color.accentColor)
                        .frame(width: geo.size.width * pct)
                }
            }
            .frame(height: 6)
            .padding(.top, 6)
            .accessibilityHidden(true)
        }
        .padding(.top, 8)
    }

    private var categoryCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("This month")
                .font(.headline)
            ForEach(breakdown, id: \.category) { row in
                let maxTotal = breakdown.first?.total ?? 1
                let pct = maxTotal > 0 ? NSDecimalNumber(decimal: row.total / maxTotal).doubleValue : 0
                HStack(spacing: 12) {
                    CategoryGlyph(category: row.category, size: 32)
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text(row.category)
                                .font(.subheadline.weight(.semibold))
                            Spacer()
                            Text(Money.format(row.total))
                                .font(.subheadline.monospacedDigit())
                                .foregroundStyle(.secondary)
                        }
                        GeometryReader { geo in
                            ZStack(alignment: .leading) {
                                Capsule().fill(Color.secondary.opacity(0.12))
                                Capsule()
                                    .fill(Color.accentColor.opacity(0.85))
                                    .frame(width: geo.size.width * pct)
                            }
                        }
                        .frame(height: 5)
                    }
                }
            }
        }
        .padding(16)
        .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private var recentCard: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text("Recent")
                    .font(.headline)
                Spacer()
                Button("See all") { tab = .activity }
                    .font(.subheadline.weight(.semibold))
                    .accessibilityIdentifier("home.seeAll")
            }
            .padding(.bottom, 8)
            if recent.isEmpty {
                Text("Nothing yet. Hold the mic, or type.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .padding(.vertical, 12)
            } else {
                ForEach(recent) { entry in
                    EntryRow(entry: entry)
                    if entry.id != recent.last?.id {
                        Divider().opacity(0.5)
                    }
                }
            }
        }
        .padding(16)
        .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private var micBar: some View {
        VStack(spacing: 8) {
            HStack(spacing: 16) {
                Button {
                    Haptics.light()
                    showManual = true
                } label: {
                    Image(systemName: "keyboard")
                        .font(.title3.weight(.semibold))
                        .frame(width: 48, height: 48)
                        .background(.ultraThinMaterial, in: Circle())
                }
                .accessibilityLabel("Type an expense")
                .accessibilityIdentifier("home.type")

                Button {
                    Haptics.medium()
                    listeningPulse.toggle()
                    showVoice = true
                } label: {
                    ZStack {
                        Circle()
                            .fill(Color.accentColor)
                            .frame(width: 74, height: 74)
                            .shadow(color: Color.accentColor.opacity(0.35), radius: 16, y: 8)
                        Image(systemName: "mic.fill")
                            .font(.system(size: 28, weight: .semibold))
                            .foregroundStyle(.white)
                            .symbolEffect(.pulse, isActive: showVoice)
                    }
                }
                .accessibilityLabel("Speak an expense")
                .accessibilityIdentifier("home.mic")
                .sensoryFeedback(.impact(flexibility: .solid, intensity: 0.85), trigger: listeningPulse)

                Button {
                    tab = .trips
                } label: {
                    Image(systemName: "airplane")
                        .font(.title3.weight(.semibold))
                        .frame(width: 48, height: 48)
                        .background(.ultraThinMaterial, in: Circle())
                }
                .accessibilityLabel("Open trips")
                .accessibilityIdentifier("home.trips")
            }
            Text("Hold or tap to talk")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(.top, 8)
        .padding(.bottom, 8)
        .frame(maxWidth: .infinity)
        .background(.bar)
    }
}

struct ActiveTripBanner: View {
    var trip: Trip
    var onOpen: () -> Void

    var body: some View {
        Button(action: onOpen) {
            HStack(spacing: 14) {
                Image(systemName: "airplane.circle.fill")
                    .font(.title)
                    .foregroundStyle(Color.accentColor)
                    .symbolRenderingMode(.hierarchical)
                VStack(alignment: .leading, spacing: 2) {
                    Text(trip.name)
                        .font(.headline)
                        .foregroundStyle(.primary)
                    Text("\(Money.format(LedgerMath.dailyLeftINR(trip))) / day left")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
            .padding(16)
            .background(Color.accentColor.opacity(0.10), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("home.activeTrip")
    }
}

struct EntryRow: View {
    var entry: LedgerEntry
    var body: some View {
        HStack(spacing: 12) {
            CategoryGlyph(category: entry.category, size: 40)
            VStack(alignment: .leading, spacing: 2) {
                Text(entry.payee.isEmpty ? entry.category : entry.payee)
                    .font(.body.weight(.semibold))
                    .lineLimit(1)
                HStack(spacing: 8) {
                    Text(entry.category)
                    Text("·")
                    Text(entry.payment)
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                Text(Money.format(entry.amount))
                    .font(.body.weight(.semibold).monospacedDigit())
                Text(Dates.short(entry.date))
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }
        }
        .padding(.vertical, 6)
        .accessibilityElement(children: .combine)
    }
}
