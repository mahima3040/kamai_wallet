import SwiftUI

// MARK: - Card

struct PTCard<Content: View>: View {
    var padding: CGFloat = PT.Space.l
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: PT.Space.m) { content }
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(PT.Color.card)
            .clipShape(RoundedRectangle(cornerRadius: PT.Radius.large, style: .continuous))
            .shadow(color: .black.opacity(0.05), radius: 8, y: 2)
    }
}

// MARK: - Buttons

struct PTPrimaryButtonStyle: ButtonStyle {
    var color: Color = PT.Color.cyan
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(PT.Font.headline)
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(color.opacity(configuration.isPressed ? 0.8 : 1))
            .clipShape(RoundedRectangle(cornerRadius: PT.Radius.medium, style: .continuous))
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
    }
}

struct PTSecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(PT.Font.headline)
            .foregroundStyle(PT.Color.blue)
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(PT.Color.cyanTint.opacity(configuration.isPressed ? 0.6 : 1))
            .clipShape(RoundedRectangle(cornerRadius: PT.Radius.medium, style: .continuous))
    }
}

extension ButtonStyle where Self == PTPrimaryButtonStyle {
    static var ptPrimary: PTPrimaryButtonStyle { PTPrimaryButtonStyle() }
    static var ptNavy: PTPrimaryButtonStyle { PTPrimaryButtonStyle(color: PT.Color.navy) }
}

extension ButtonStyle where Self == PTSecondaryButtonStyle {
    static var ptSecondary: PTSecondaryButtonStyle { PTSecondaryButtonStyle() }
}

// MARK: - Icon badge

struct PTIconBadge: View {
    let systemName: String
    var tint: Color = PT.Color.blue
    var background: Color = PT.Color.cyanTint
    var size: CGFloat = 40

    var body: some View {
        Image(systemName: systemName)
            .font(.system(size: size * 0.42, weight: .semibold))
            .foregroundStyle(tint)
            .frame(width: size, height: size)
            .background(background)
            .clipShape(Circle())
            .accessibilityHidden(true)
    }
}

// MARK: - Progress

struct PTProgressBar: View {
    let value: Double
    var tint: Color = PT.Color.cyan
    var height: CGFloat = 8

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(PT.Color.line)
                Capsule().fill(tint)
                    .frame(width: max(height, geo.size.width * min(1, max(0, value))))
                    .opacity(value <= 0 ? 0 : 1)
            }
        }
        .frame(height: height)
        .animation(.easeOut(duration: 0.4), value: value)
        .accessibilityValue("\(Int(value * 100)) percent")
    }
}

// MARK: - Chips and labels

struct PTChip: View {
    let text: String
    var icon: String? = nil
    var tint: Color = PT.Color.blue
    var background: Color = PT.Color.cyanTint

    var body: some View {
        HStack(spacing: 4) {
            if let icon { Image(systemName: icon).font(.system(size: 11, weight: .bold)) }
            Text(text).font(PT.Font.micro).lineLimit(1)
        }
        .fixedSize()
        .foregroundStyle(tint)
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(background)
        .clipShape(Capsule())
    }
}

struct PTSectionHeader: View {
    let title: String
    var subtitle: String? = nil
    var action: (title: String, run: () -> Void)? = nil

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(PT.Font.headline).foregroundStyle(PT.Color.ink)
                if let subtitle { Text(subtitle).font(PT.Font.caption).foregroundStyle(PT.Color.inkSecondary) }
            }
            Spacer()
            if let action {
                Button(action.title, action: action.run)
                    .font(PT.Font.caption.weight(.semibold))
                    .foregroundStyle(PT.Color.blue)
            }
        }
    }
}

/// Title with an optional supporting line underneath.
struct TitleText: View {
    let title: String
    var subtitle: String? = nil
    var font: Font = PT.Font.headline
    var color: Color = PT.Color.ink

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(font).foregroundStyle(color)
            if let subtitle {
                Text(subtitle).font(PT.Font.caption).foregroundStyle(color.opacity(0.65))
            }
        }
    }
}

// MARK: - Transaction row

struct TransactionRow: View {
    let transaction: WalletTransaction

    var body: some View {
        HStack(spacing: PT.Space.m) {
            PTIconBadge(systemName: icon, tint: transaction.place.color,
                        background: transaction.place.color.opacity(0.12), size: 36)
            VStack(alignment: .leading, spacing: 2) {
                Text(transaction.title).font(PT.Font.body).foregroundStyle(PT.Color.ink).lineLimit(1)
                Text("\(DateText.short(transaction.date)) · \(transaction.subtitle)")
                    .font(PT.Font.caption).foregroundStyle(PT.Color.inkSecondary).lineLimit(1)
            }
            Spacer(minLength: 8)
            if transaction.amount > 0 {
                Text((transaction.isCredit ? "+" : "−") + Rupee.format(transaction.amount))
                    .font(PT.Font.body.weight(.semibold))
                    .foregroundStyle(transaction.isCredit ? PT.Color.success : PT.Color.ink)
            }
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
    }

    private var icon: String {
        switch transaction.kind {
        case .earning: return "qrcode"
        case .personalIn: return "person.fill"
        case .spend: return "cart.fill"
        case .billPaid: return "checkmark.seal.fill"
        case .walletLoad: return "arrow.down.to.line"
        case .bucketToBank: return "arrow.uturn.left"
        case .loanIn, .loanRepay: return "bolt.fill"
        case .invest: return "leaf.fill"
        }
    }
}

// MARK: - Money place tile (Bank / Wallet / Bachat)

struct MoneyPlaceTile: View {
    let place: MoneyPlace
    let amount: Int
    let caption: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Image(systemName: place.icon).font(.system(size: 12, weight: .bold))
                Text(place.title).font(PT.Font.micro)
            }
            .foregroundStyle(place.color)
            Text(Rupee.format(amount)).font(.system(size: 17, weight: .bold, design: .rounded))
                .foregroundStyle(PT.Color.ink).minimumScaleFactor(0.7).lineLimit(1)
            Text(caption).font(.system(size: 10)).foregroundStyle(PT.Color.inkSecondary).lineLimit(2)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(place.color.opacity(0.07))
        .clipShape(RoundedRectangle(cornerRadius: PT.Radius.medium, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Split visual: how money is divided

struct SplitBar: View {
    let bills: Double
    let spend: Double

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            GeometryReader { geo in
                HStack(spacing: 2) {
                    Rectangle().fill(PT.Color.navy.opacity(0.85)).frame(width: geo.size.width * bills)
                    Rectangle().fill(PT.Color.cyan).frame(width: geo.size.width * spend)
                    Rectangle().fill(PT.Color.line)
                }
                .clipShape(Capsule())
            }
            .frame(height: 14)
            HStack(spacing: PT.Space.m) {
                legend(color: PT.Color.navy.opacity(0.85), text: "Bills \(Rupee.percent(bills))")
                legend(color: PT.Color.cyan, text: "Spending \(Rupee.percent(spend))")
                legend(color: PT.Color.line, text: "Bank \(Rupee.percent(max(0, 1 - bills - spend)))")
            }
        }
        .animation(.easeOut(duration: 0.25), value: bills)
    }

    private func legend(color: Color, text: String) -> some View {
        HStack(spacing: 4) {
            Circle().fill(color).frame(width: 8, height: 8)
            Text(text).font(PT.Font.micro).foregroundStyle(PT.Color.inkSecondary)
        }
    }
}

// MARK: - Toast

struct ToastView: View {
    let message: String
    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "checkmark.circle.fill").foregroundStyle(PT.Color.success)
            Text(message).font(PT.Font.caption.weight(.medium)).foregroundStyle(.white)
        }
        .padding(.horizontal, 16).padding(.vertical, 12)
        .background(PT.Color.ink.opacity(0.92))
        .clipShape(Capsule())
        .shadow(radius: 8)
        .padding(.top, 8)
    }
}
