import SwiftUI

enum ZenithTheme {
    static let accent = Color.accentColor
    static let leftover = Font.system(size: 52, weight: .bold, design: .rounded)
    static let money = Font.system(.title, design: .rounded).weight(.bold)
}

struct AmountText: View {
    var value: Decimal
    var size: CGFloat = 52
    var precise: Bool = false
    var color: Color = .primary

    var body: some View {
        Text(Money.format(value, precise: precise))
            .font(.system(size: size, weight: .bold, design: .rounded))
            .monospacedDigit()
            .foregroundStyle(color)
            .minimumScaleFactor(0.5)
            .lineLimit(1)
            .accessibilityLabel(Money.format(value, precise: precise) + " rupees")
    }
}

struct CategoryGlyph: View {
    var category: String
    var size: CGFloat = 36

    var body: some View {
        let cat = LedgerSchema.Category(rawValue: category) ?? .other
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.32, style: .continuous)
                .fill(Color.accentColor.opacity(0.14))
            Image(systemName: cat.symbol)
                .font(.system(size: size * 0.42, weight: .semibold))
                .foregroundStyle(Color.accentColor)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

struct PaymentPill: View {
    var payment: String
    var body: some View {
        let method = LedgerSchema.Payment(rawValue: payment) ?? .other
        Label(method.rawValue, systemImage: method.symbol)
            .font(.caption.weight(.semibold))
            .foregroundStyle(.secondary)
            .labelStyle(.titleAndIcon)
    }
}

struct ZenithCard<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        content
            .padding(16)
            .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}
