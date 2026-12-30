import SwiftData
import SwiftUI

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @Query private var settings: [AppSettings]
    @Query private var entries: [LedgerEntry]
    @State private var allowanceText = ""
    @State private var nameText = ""

    private var current: AppSettings? { settings.first }

    var body: some View {
        NavigationStack {
            Form {
                Section("You") {
                    TextField("Name", text: $nameText)
                        .textContentType(.givenName)
                        .onSubmit { save() }
                        .accessibilityIdentifier("settings.name")
                    HStack {
                        Text("Allowance")
                        Spacer()
                        TextField("0", text: $allowanceText)
                            .keyboardType(.numberPad)
                            .multilineTextAlignment(.trailing)
                            .frame(maxWidth: 140)
                            .accessibilityIdentifier("settings.allowance")
                    }
                    Button("Save") { save() }
                        .accessibilityIdentifier("settings.save")
                }
                Section("This iPhone") {
                    LabeledContent("Entries", value: "\(entries.count)")
                    LabeledContent("Speech", value: "On-device · Apple")
                    LabeledContent("Sync", value: SyncRegistry.current.id == "none" ? "Off (local only)" : SyncRegistry.current.id)
                }
                Section {
                    Text("Zenith never writes to Notion or any other ledger from this app. A sync adapter seam exists for later.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("You")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { save(); dismiss() } }
            }
            .onAppear {
                nameText = current?.userName ?? ""
                if let allowance = current?.monthlyAllowance {
                    allowanceText = NSDecimalNumber(decimal: allowance).stringValue
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private func save() {
        current?.userName = nameText.trimmingCharacters(in: .whitespacesAndNewlines)
        let digits = allowanceText.filter(\.isNumber)
        if let value = Decimal(string: digits), value > 0 {
            current?.monthlyAllowance = value
        }
        try? current?.modelContext?.save()
        LedgerMath.publishWidget(settings: current, entries: entries)
        Haptics.light()
    }
}
