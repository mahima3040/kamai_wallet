import SwiftUI
import Observation

/// Grow: the path from wallet into savings, credit and insurance (BFSI).
@MainActor
@Observable
final class GrowViewModel {
    let store: WalletStore
    var investing: SavingsProduct?
    var advanceOffer: LoanOffer?

    init(store: WalletStore) { self.store = store }

    var suggestion: SavingsSuggestion? { store.dependencies.savings.suggestion() }

    var businessBuffer: Int {
        store.dependencies.savings.businessBuffer(for: store.profile?.earnerType ?? .dailySeller)
    }

    /// Days with money set aside for bills: a simple credit-readiness signal for thin-file users.
    var discipline: Int { store.transactions.filter { $0.kind == .walletLoad }.count }

    var creditStage: (title: String, detail: String, progress: Double) {
        let days = discipline
        switch days {
        case ..<7: return ("Starting", "Fill buckets for 7 days to unlock Kamai Advance", Double(days) / 7)
        case ..<30: return ("Reliable", "30 days to unlock a larger business loan offer", Double(days) / 30)
        default: return ("Trusted", "Eligible for a business loan offer (demo)", 1)
        }
    }

    func invest(_ product: SavingsProduct, amount: Int) {
        store.dependencies.savings.invest(amount: amount, product: product)
        store.refresh()
        investing = nil
        store.showToast("Invested \(Rupee.format(amount)) in \(product.name)")
    }

    func openAdvance() {
        guard let alert = store.shortfall else { return }
        advanceOffer = store.dependencies.advance.offer(for: alert)
    }

    func accept(_ offer: LoanOffer) {
        store.dependencies.advance.accept(offer)
        store.refresh()
        advanceOffer = nil
        store.showToast("\(Rupee.format(offer.amount)) added to \(offer.bucketName)")
    }
}

struct GrowView: View {
    @State private var viewModel: GrowViewModel

    init(store: WalletStore) {
        _viewModel = State(initialValue: GrowViewModel(store: store))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: PT.Space.l) {
                savingsCard
                creditCard
                insuranceCard
                whyCard
            }
            .padding(PT.Space.l)
        }
        .background(PT.Color.canvas)
        .navigationTitle("Grow")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $viewModel.investing) { product in
            InvestSheet(product: product, suggested: viewModel.suggestion?.amount ?? 1000) { amount in
                viewModel.invest(product, amount: amount)
            }
            .presentationDetents([.height(340)])
        }
        .sheet(item: Binding(get: { viewModel.advanceOffer.map { IdentifiedOffer(offer: $0) } },
                             set: { if $0 == nil { viewModel.advanceOffer = nil } })) { item in
            AdvanceOfferView(offer: item.offer) { viewModel.accept(item.offer) }
        }
    }

    // MARK: Savings

    private var savingsCard: some View {
        PTCard {
            HStack {
                PTIconBadge(systemName: "leaf.fill", tint: PT.Color.savings, background: PT.Color.successTint, size: 44)
                TitleText(title: "Savings", subtitle: "Wallets pay no interest, so extra money grows here")
                Spacer()
                Text(Rupee.format(viewModel.store.profile?.savingsBalance ?? 0)).font(PT.Font.amount)
            }
            if let suggestion = viewModel.suggestion {
                Text("You have \(Rupee.format(suggestion.amount)) extra in your bank, after keeping \(Rupee.format(viewModel.businessBuffer)) aside.")
                    .font(PT.Font.body)
                ForEach(suggestion.products) { product in
                    Button { viewModel.investing = product } label: {
                        HStack(spacing: PT.Space.m) {
                            Image(systemName: product.icon).foregroundStyle(PT.Color.savings).frame(width: 28)
                            TitleText(title: product.name, subtitle: product.detail, font: PT.Font.body.weight(.semibold))
                            Spacer()
                            Image(systemName: "chevron.right").foregroundStyle(PT.Color.inkSecondary)
                        }
                        .padding(PT.Space.m)
                        .background(PT.Color.canvas)
                        .clipShape(RoundedRectangle(cornerRadius: PT.Radius.medium))
                    }
                    .buttonStyle(.plain)
                }
                Text("Options shown for information only. Not personalised investment advice.")
                    .font(PT.Font.micro).foregroundStyle(PT.Color.inkSecondary)
            } else {
                Text("No extra money yet. Once your buckets are full, we'll suggest where the rest can grow.")
                    .font(PT.Font.caption).foregroundStyle(PT.Color.inkSecondary)
            }
        }
    }

    // MARK: Credit

    private var creditCard: some View {
        PTCard {
            HStack {
                PTIconBadge(systemName: "bolt.fill", tint: .white, background: PT.Color.navy, size: 44)
                TitleText(title: "Kamai Advance", subtitle: "Small credit, only when a bill is at risk")
                Spacer()
            }
            if let loan = viewModel.store.profile?.loanOutstanding, loan > 0 {
                Text("Outstanding: \(Rupee.format(loan)) · ₹100/day from bank").font(PT.Font.body.weight(.semibold))
            }
            let stage = viewModel.creditStage
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("Trust score: \(stage.title)").font(PT.Font.caption.weight(.semibold))
                    Spacer()
                    Text("\(viewModel.discipline) days").font(PT.Font.caption).foregroundStyle(PT.Color.inkSecondary)
                }
                PTProgressBar(value: stage.progress, tint: PT.Color.navy)
                Text(stage.detail).font(PT.Font.caption).foregroundStyle(PT.Color.inkSecondary)
            }
            if let alert = viewModel.store.shortfall {
                Button("Get \(Rupee.format(alert.shortfall)) for \(alert.bucketName.lowercased())") { viewModel.openAdvance() }
                    .buttonStyle(.ptNavy)
            }
        }
    }

    // MARK: Insurance (roadmap)

    private var insuranceCard: some View {
        PTCard {
            HStack {
                PTIconBadge(systemName: "cross.case.fill", tint: PT.Color.warning, background: PT.Color.warningTint, size: 44)
                TitleText(title: "Health cover · ₹2/day", subtitle: "Daily premium paid from Ready to spend")
                Spacer()
                PTChip(text: "Coming soon", tint: PT.Color.warning, background: PT.Color.warningTint)
            }
        }
    }

    // MARK: Explainer

    private var whyCard: some View {
        PTCard {
            PTSectionHeader(title: "Why your money is in three places")
            explainer(.wallet, "Only this month's bills and a few days of spending. Well within wallet limits.")
            explainer(.bank, "Business money. Pay suppliers without wallet transfer limits.")
            explainer(.savings, "Extra money. Grows in an FD or fund; wallets pay no interest.")
        }
    }

    private func explainer(_ place: MoneyPlace, _ text: String) -> some View {
        HStack(alignment: .top, spacing: PT.Space.m) {
            Image(systemName: place.icon).foregroundStyle(place.color).frame(width: 24)
            TitleText(title: place.title, subtitle: text, font: PT.Font.body.weight(.semibold))
        }
    }
}

private struct IdentifiedOffer: Identifiable {
    let offer: LoanOffer
    var id: String { "\(offer.bucketName)-\(offer.amount)" }
}

private struct InvestSheet: View {
    let product: SavingsProduct
    let suggested: Int
    let invest: (Int) -> Void
    @State private var amount: Double

    init(product: SavingsProduct, suggested: Int, invest: @escaping (Int) -> Void) {
        self.product = product
        self.suggested = suggested
        self.invest = invest
        _amount = State(initialValue: Double(suggested))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: PT.Space.l) {
            TitleText(title: product.name, subtitle: product.detail, font: PT.Font.title)
            Text(Rupee.format(Int(amount))).font(PT.Font.amountLarge)
            Slider(value: $amount, in: 500...Double(max(suggested, 1000)), step: 500).tint(PT.Color.savings)
            Text("Bank → Savings. Demo only; nothing is actually invested.").font(PT.Font.caption).foregroundStyle(PT.Color.inkSecondary)
            Button("Invest \(Rupee.format(Int(amount)))") { invest(Int(amount)) }
                .buttonStyle(PTPrimaryButtonStyle(color: PT.Color.savings))
        }
        .padding(PT.Space.l)
    }
}
