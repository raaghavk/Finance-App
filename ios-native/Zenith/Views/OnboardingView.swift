import SwiftData
import SwiftUI

struct OnboardingView: View {
    @Environment(\.modelContext) private var modelContext
    @Query private var settings: [AppSettings]
    @State private var step = 0
    @State private var name = ""
    @State private var allowanceText = ""

    private var current: AppSettings? { settings.first }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            progress
                .padding(.top, 8)
            TabView(selection: $step) {
                welcome.tag(0)
                nameStep.tag(1)
                allowanceStep.tag(2)
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .animation(.spring(response: 0.45, dampingFraction: 0.86), value: step)
        }
        .padding(.horizontal, 24)
        .padding(.bottom, 24)
        .background(Color(uiColor: .systemGroupedBackground).ignoresSafeArea())
        .accessibilityElement(children: .contain)
    }

    private var progress: some View {
        HStack(spacing: 6) {
            ForEach(0..<3, id: \.self) { i in
                Capsule()
                    .fill(i <= step ? Color.accentColor : Color.secondary.opacity(0.2))
                    .frame(height: 4)
            }
        }
        .padding(.top, 12)
        .accessibilityLabel("Step \(step + 1) of 3")
    }

    private var welcome: some View {
        VStack(alignment: .leading, spacing: 18) {
            Spacer()
            Image(systemName: "mic.circle.fill")
                .font(.system(size: 56))
                .foregroundStyle(Color.accentColor)
                .symbolRenderingMode(.hierarchical)
            Text("Say what you spent.")
                .font(.largeTitle.bold())
            Text("Zenith is a local ledger for trips and the month. No ads, no accounts, nothing leaves this iPhone.")
                .font(.body)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer()
            Button {
                Haptics.light()
                step = 1
            } label: {
                Text("Continue")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .accessibilityIdentifier("onboarding.continue")
        }
    }

    private var nameStep: some View {
        VStack(alignment: .leading, spacing: 18) {
            Spacer()
            Text("What should we call you?")
                .font(.largeTitle.bold())
            TextField("Your name", text: $name)
                .font(.title2.weight(.semibold))
                .textContentType(.givenName)
                .submitLabel(.next)
                .padding(.vertical, 12)
                .accessibilityIdentifier("onboarding.nameField")
                .onSubmit { advanceName() }
            Text("Friends on a trip see this name. No account.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Spacer()
            Button(action: advanceName) {
                Text("Continue")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
            }
            .buttonStyle(.borderedProminent)
            .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
            .accessibilityIdentifier("onboarding.nameContinue")
        }
    }

    private var allowanceStep: some View {
        VStack(alignment: .leading, spacing: 18) {
            Spacer()
            Text("Monthly allowance")
                .font(.largeTitle.bold())
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text("₹")
                    .font(.system(size: 40, weight: .bold, design: .rounded))
                    .foregroundStyle(.secondary)
                TextField("15,000", text: $allowanceText)
                    .font(.system(size: 40, weight: .bold, design: .rounded))
                    .keyboardType(.numberPad)
                    .accessibilityIdentifier("onboarding.allowanceField")
            }
            Text("Home shows what’s left. You can change this later.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Spacer()
            Button(action: finish) {
                Text("Start tracking")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
            }
            .buttonStyle(.borderedProminent)
            .disabled(parsedAllowance <= 0)
            .accessibilityIdentifier("onboarding.finish")
        }
    }

    private var parsedAllowance: Decimal {
        let digits = allowanceText.filter(\.isNumber)
        return Decimal(string: digits) ?? 0
    }

    private func advanceName() {
        guard !name.trimmingCharacters(in: .whitespaces).isEmpty else { return }
        Haptics.light()
        step = 2
    }

    private func finish() {
        guard parsedAllowance > 0 else { return }
        let s = current ?? {
            let created = AppSettings()
            modelContext.insert(created)
            return created
        }()
        s.userName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        s.monthlyAllowance = parsedAllowance
        s.onboardingComplete = true
        try? modelContext.save()
        LedgerMath.publishWidget(settings: s, entries: [])
        Haptics.success()
    }
}
