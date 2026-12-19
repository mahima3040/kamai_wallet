import SwiftUI
import Observation

@MainActor
@Observable
final class PayViewModel {
    enum Stage: Equatable { case merchants, amount(Merchant), success(Merchant, Int, String) }

    let store: WalletStore
    var stage: Stage = .merchants
    var amountText = ""
    var showSourceChoice = false
    var errorMessage: String?

    static let merchants = [
        Merchant(id: "kirana", name: "Sharma General Store", category: "Groceries", icon: "basket.fill"),
        Merchant(id: "sabzi", name: "Raju Vegetables", category: "Milk & vegetables", icon: "leaf.fill"),
        Merchant(id: "wholesale", name: "Wholesale Mart", category: "Business stock", icon: "shippingbox.fill"),
        Merchant(id: "medical", name: "City Medical", category: "Medicine", icon: "cross.case.fill"),
        Merchant(id: "petrol", name: "City Petrol Pump", category: "Fuel", icon: "fuelpump.fill"),
        Merchant(id: "chai", name: "Corner Tea Point", category: "Food", icon: "cup.and.saucer.fill"),
    ]

    init(store: WalletStore) { self.store = store }

    var amount: Int { Int(amountText) ?? 0 }
    var spendBalance: Int { store.profile?.spendBalance ?? 0 }
    var bankBalance: Int { store.profile?.bankBalance ?? 0 }
    var exceedsReady: Bool { amount > spendBalance }
    var exceedsSafeToday: Bool { amount > store.safeToSpendToday && !exceedsReady }

    /// The bucket whose due date is furthest away: least harmful to borrow from.
    var bucketToUnlock: Bucket? {
        let today = store.profile?.simulatedDate ?? Date()
        return store.buckets.filter { $0.balance + spendBalance >= amount }
            .max { DateMath.daysUntil(dueDay: $0.dueDay, from: today) < DateMath.daysUntil(dueDay: $1.dueDay, from: today) }
    }

    func pick(_ merchant: Merchant) {
        amountText = ""
        withAnimation(.snappy) { stage = .amount(merchant) }
    }

    func press(_ key: String) {
        switch key {
        case "⌫": amountText = String(amountText.dropLast())
        default: if amountText.count < 6 { amountText = (amountText + key).replacingOccurrences(of: "^0+", with: "", options: .regularExpression) }
        }
    }

    func pay(_ merchant: Merchant, from source: PaySource) {
        do {
            try store.dependencies.payMerchant.execute(merchant: merchant, amount: amount, source: source)
            store.refresh()
            let label: String
            switch source {
            case .wallet: label = "Paid from Ready to spend"
            case .bank: label = "Paid by UPI from bank"
            case .bucket: label = "Paid by unlocking a bill bucket"
            }
            showSourceChoice = false
            withAnimation(.snappy) { stage = .success(merchant, amount, label) }
        } catch {
            errorMessage = "Not enough balance"
        }
    }

    func reset() {
        amountText = ""
        withAnimation(.snappy) { stage = .merchants }
    }
}

struct PayView: View {
    @Environment(WalletStore.self) private var store
    @State private var viewModel: PayViewModel

    init(store: WalletStore) {
        _viewModel = State(initialValue: PayViewModel(store: store))
    }

    var body: some View {
        Group {
            switch viewModel.stage {
            case .merchants: merchantList
            case .amount(let merchant): AmountEntryView(viewModel: viewModel, merchant: merchant)
            case .success(let merchant, let amount, let source): success(merchant, amount, source)
            }
        }
        .background(PT.Color.canvas)
        .navigationTitle("Scan & Pay")
        .navigationBarTitleDisplayMode(.inline)
        .alert(viewModel.errorMessage ?? "", isPresented: Binding(get: { viewModel.errorMessage != nil }, set: { if !$0 { viewModel.errorMessage = nil } })) {
            Button("OK", role: .cancel) {}
        }
    }

    private var merchantList: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: PT.Space.l) {
                ZStack {
                    RoundedRectangle(cornerRadius: PT.Radius.large).fill(PT.Color.ink)
                    RoundedRectangle(cornerRadius: 12).stroke(PT.Color.cyan, style: StrokeStyle(lineWidth: 3, dash: [24, 12]))
                        .frame(width: 170, height: 170)
                    Image(systemName: "qrcode.viewfinder").font(.system(size: 44)).foregroundStyle(.white)
                    Text("Camera is off in this prototype")
                        .font(PT.Font.micro).foregroundStyle(.white.opacity(0.7))
                        .frame(maxHeight: .infinity, alignment: .bottom)
                        .padding(.bottom, 12)
                }
                .frame(height: 230)

                HStack {
                    Image(systemName: MoneyPlace.wallet.icon).foregroundStyle(PT.Color.wallet)
                    TitleText(title: "Paying from Ready to spend", subtitle: "Kamai · Paytm Wallet", font: PT.Font.body.weight(.semibold))
                    Spacer()
                    Text(Rupee.format(viewModel.spendBalance)).font(PT.Font.headline)
                }
                .padding(PT.Space.m)
                .background(PT.Color.cyanTint)
                .clipShape(RoundedRectangle(cornerRadius: PT.Radius.medium))

                PTSectionHeader(title: "Nearby shops", subtitle: "Demo: tap a shop as if you scanned its QR")
                VStack(spacing: 0) {
                    ForEach(PayViewModel.merchants) { merchant in
                        Button { viewModel.pick(merchant) } label: {
                            HStack(spacing: PT.Space.m) {
                                PTIconBadge(systemName: merchant.icon)
                                TitleText(title: merchant.name, subtitle: merchant.category, font: PT.Font.body.weight(.semibold))
                                Spacer()
                                Image(systemName: "chevron.right").foregroundStyle(PT.Color.inkSecondary)
                            }
                            .padding(PT.Space.m)
                        }
                        .buttonStyle(.plain)
                        Divider().padding(.leading, 64)
                    }
                }
                .background(PT.Color.card)
                .clipShape(RoundedRectangle(cornerRadius: PT.Radius.large))
            }
            .padding(PT.Space.l)
        }
    }

    private func success(_ merchant: Merchant, _ amount: Int, _ source: String) -> some View {
        VStack(spacing: PT.Space.l) {
            Spacer()
            Image(systemName: "checkmark.circle.fill").font(.system(size: 80)).foregroundStyle(PT.Color.success)
                .symbolEffect(.bounce, value: amount)
            Text(Rupee.format(amount)).font(PT.Font.hero)
            Text("Paid to \(merchant.name)").font(PT.Font.headline)
            Text(source).font(PT.Font.caption).foregroundStyle(PT.Color.inkSecondary)
            PTCard {
                HStack {
                    Text("Still safe to spend today").font(PT.Font.body)
                    Spacer()
                    Text(Rupee.format(store.safeToSpendToday)).font(PT.Font.headline)
                }
            }
            Spacer()
            Button("Done", action: viewModel.reset).buttonStyle(.ptPrimary)
        }
        .padding(PT.Space.l)
    }
}

private struct AmountEntryView: View {
    @Bindable var viewModel: PayViewModel
    let merchant: Merchant

    var body: some View {
        VStack(spacing: PT.Space.l) {
            HStack(spacing: PT.Space.m) {
                Button { viewModel.reset() } label: { Image(systemName: "chevron.left").font(.title3) }
                    .accessibilityLabel("Back to shops")
                PTIconBadge(systemName: merchant.icon)
                TitleText(title: merchant.name, subtitle: "Paytm QR · \(merchant.category)")
                Spacer()
            }

            Spacer()
            Text(viewModel.amount == 0 ? "₹0" : Rupee.format(viewModel.amount))
                .font(.system(size: 52, weight: .bold, design: .rounded))
                .foregroundStyle(viewModel.amount == 0 ? PT.Color.inkSecondary : PT.Color.ink)
                .contentTransition(.numericText())
            guidance
            Spacer()

            keypad

            Button(viewModel.exceedsReady ? "Choose how to pay" : "Pay \(Rupee.format(viewModel.amount))") {
                if viewModel.exceedsReady { viewModel.showSourceChoice = true } else { viewModel.pay(merchant, from: .wallet) }
            }
            .buttonStyle(.ptPrimary)
            .disabled(viewModel.amount == 0)
            .opacity(viewModel.amount == 0 ? 0.5 : 1)
        }
        .padding(PT.Space.l)
        .confirmationDialog("Ready to spend has \(Rupee.format(viewModel.spendBalance)). How do you want to pay the rest?",
                            isPresented: $viewModel.showSourceChoice, titleVisibility: .visible) {
            if viewModel.bankBalance >= viewModel.amount {
                Button("UPI from bank · \(Rupee.format(viewModel.bankBalance)) available") { viewModel.pay(merchant, from: .bank) }
            }
            if let bucket = viewModel.bucketToUnlock {
                Button("Unlock \(bucket.name) bucket (affects this bill)", role: .destructive) { viewModel.pay(merchant, from: .bucket(bucket.id)) }
            }
            Button("Cancel", role: .cancel) {}
        }
    }

    @ViewBuilder private var guidance: some View {
        if viewModel.exceedsReady {
            Label("More than your spending money", systemImage: "exclamationmark.triangle.fill")
                .font(PT.Font.caption).foregroundStyle(PT.Color.danger)
        } else if viewModel.exceedsSafeToday {
            Label("Above today's safe amount", systemImage: "exclamationmark.circle.fill")
                .font(PT.Font.caption).foregroundStyle(PT.Color.warning)
        } else {
            Text("Ready to spend: \(Rupee.format(viewModel.spendBalance))").font(PT.Font.caption).foregroundStyle(PT.Color.inkSecondary)
        }
    }

    private var keypad: some View {
        let keys = ["1", "2", "3", "4", "5", "6", "7", "8", "9", "00", "0", "⌫"]
        return LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 3), spacing: 8) {
            ForEach(keys, id: \.self) { key in
                Button { viewModel.press(key) } label: {
                    Text(key).font(.system(size: 24, weight: .medium, design: .rounded))
                        .frame(maxWidth: .infinity, minHeight: 52)
                        .background(PT.Color.card)
                        .foregroundStyle(PT.Color.ink)
                        .clipShape(RoundedRectangle(cornerRadius: PT.Radius.medium))
                }
                .accessibilityLabel(key == "⌫" ? "Delete" : key)
            }
        }
    }
}
