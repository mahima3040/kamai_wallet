import SwiftUI
import Charts
import Observation

@MainActor
@Observable
final class InsightsViewModel {
    enum Filter: String, CaseIterable, Identifiable {
        case all = "All", bank = "Bank", wallet = "Wallet", savings = "Savings"
        var id: String { rawValue }
    }

    let store: WalletStore
    var filter: Filter = .all

    init(store: WalletStore) { self.store = store }

    var filtered: [WalletTransaction] {
        switch filter {
        case .all: return store.transactions
        case .bank: return store.transactions.filter { $0.place == .bank }
        case .wallet: return store.transactions.filter { $0.place == .wallet }
        case .savings: return store.transactions.filter { $0.place == .savings }
        }
    }

    private func sum(_ kinds: Set<TransactionKind>) -> Int {
        store.transactions.filter { kinds.contains($0.kind) }.reduce(0) { $0 + $1.amount }
    }

    var earned: Int { sum([.earning]) }
    var billsPaid: Int { sum([.billPaid]) }
    var spent: Int { sum([.spend]) }
    var invested: Int { sum([.invest]) }

    /// Spending by category, auto-tagged from the merchant.
    var categories: [CategoryTotal] {
        var totals: [String: Int] = [:]
        for t in store.transactions where t.kind == .spend {
            totals[t.category ?? "Other", default: 0] += t.amount
        }
        return totals.map { CategoryTotal(name: $0.key, amount: $0.value) }.sorted { $0.amount > $1.amount }
    }
}

struct InsightsView: View {
    @State private var viewModel: InsightsViewModel

    init(store: WalletStore) {
        _viewModel = State(initialValue: InsightsViewModel(store: store))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: PT.Space.l) {
                summary
                if !viewModel.categories.isEmpty { categoryChart }
                history
            }
            .padding(PT.Space.l)
        }
        .background(PT.Color.canvas)
        .navigationTitle("Insights")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var summary: some View {
        PTCard {
            Text("SINCE YOU TURNED ON KAMAI").font(PT.Font.micro).foregroundStyle(PT.Color.inkSecondary)
            Grid(alignment: .leading, horizontalSpacing: PT.Space.l, verticalSpacing: PT.Space.m) {
                GridRow {
                    stat("Earned", viewModel.earned, PT.Color.success)
                    stat("Bills paid", viewModel.billsPaid, PT.Color.navy)
                }
                GridRow {
                    stat("Spent", viewModel.spent, PT.Color.cyan)
                    stat("Saved", viewModel.invested, PT.Color.savings)
                }
            }
        }
    }

    private func stat(_ title: String, _ amount: Int, _ color: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 6) {
                Circle().fill(color).frame(width: 8, height: 8)
                Text(title).font(PT.Font.caption).foregroundStyle(PT.Color.inkSecondary)
            }
            Text(Rupee.format(amount)).font(PT.Font.amount)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var categoryChart: some View {
        PTCard {
            PTSectionHeader(title: "Where your spending went", subtitle: "Auto-tagged by shop")
            Chart(viewModel.categories) { item in
                BarMark(x: .value("Amount", item.amount), y: .value("Category", item.name))
                    .foregroundStyle(PT.Color.cyan.gradient)
                    .annotation(position: .trailing) {
                        Text(Rupee.format(item.amount)).font(PT.Font.micro).foregroundStyle(PT.Color.inkSecondary)
                    }
                    .cornerRadius(4)
            }
            .chartXAxis(.hidden)
            .frame(height: CGFloat(max(1, viewModel.categories.count)) * 36)
        }
    }

    private var history: some View {
        VStack(alignment: .leading, spacing: PT.Space.s) {
            PTSectionHeader(title: "All activity", subtitle: "Every rupee, and where it went")
            Picker("Filter", selection: $viewModel.filter) {
                ForEach(InsightsViewModel.Filter.allCases) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)
            PTCard(padding: PT.Space.m) {
                if viewModel.filtered.isEmpty {
                    Text("Nothing here yet").font(PT.Font.caption).foregroundStyle(PT.Color.inkSecondary)
                }
                ForEach(viewModel.filtered) { transaction in
                    TransactionRow(transaction: transaction)
                    if transaction.id != viewModel.filtered.last?.id { Divider() }
                }
            }
        }
    }
}
