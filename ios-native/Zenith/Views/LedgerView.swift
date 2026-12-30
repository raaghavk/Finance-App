import SwiftData
import SwiftUI

struct LedgerView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \LedgerEntry.date, order: .reverse) private var entries: [LedgerEntry]
    @State private var search = ""
    @State private var showManual = false

    private var filtered: [LedgerEntry] {
        let q = search.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return entries }
        return entries.filter {
            $0.payee.lowercased().contains(q)
                || $0.category.lowercased().contains(q)
                || $0.notes.lowercased().contains(q)
                || $0.payment.lowercased().contains(q)
        }
    }

    var body: some View {
        NavigationStack {
            List {
                ForEach(filtered) { entry in
                    EntryRow(entry: entry)
                        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                            Button(role: .destructive) {
                                modelContext.delete(entry)
                                try? modelContext.save()
                            } label: {
                                Label("Delete", systemImage: "trash")
                            }
                        }
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("Activity")
            .searchable(text: $search, prompt: "Payee, category, notes")
            .overlay {
                if entries.isEmpty {
                    ContentUnavailableView("No entries", systemImage: "tray", description: Text("Speak or type from Home."))
                }
            }
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        showManual = true
                    } label: {
                        Image(systemName: "plus")
                    }
                    .accessibilityIdentifier("ledger.add")
                }
            }
            .sheet(isPresented: $showManual) {
                ManualEntryView()
            }
        }
    }
}
