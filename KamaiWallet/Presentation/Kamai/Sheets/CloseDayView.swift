import SwiftUI
import Observation

@MainActor
@Observable
final class CloseDayViewModel {
    let store: WalletStore
    let plan: SplitPlan
    var result: CloseDayResult?

    init(store: WalletStore) {
        self.store = store
        plan = store.dependencies.closeDay.preview()
    }

    var allBucketsFull: Bool { !store.buckets.isEmpty && store.buckets.allSatisfy(\.isFull) }

    func confirm() {
        let result = store.dependencies.closeDay.execute()
        store.refresh()
        withAnimation(.snappy) { self.result = result }
    }
}

/// "Close the day": one evening summary that moves today's share from bank to wallet.
struct CloseDayView: View {
    @State var viewModel: CloseDayViewModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: PT.Space.l) {
                    if let result = viewModel.result { done(result) } else { preview }
                }
                .padding(PT.Space.l)
            }
            .background(PT.Color.canvas)
            .navigationTitle("Close the day")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) { Button("Close") { dismiss() } }
            }
            .safeAreaInset(edge: .bottom) {
                Button(viewModel.result == nil ? (viewModel.plan.total > 0 ? "Confirm and move money" : "Close the day") : "Done") {
                    if viewModel.result == nil { viewModel.confirm() } else { dismiss() }
                }
                .buttonStyle(.ptPrimary)
                .padding(PT.Space.l)
                .background(.ultraThinMaterial)
            }
        }
    }

    private var preview: some View {
        VStack(alignment: .leading, spacing: PT.Space.l) {
            VStack(alignment: .leading, spacing: 4) {
                Text("You earned today").font(PT.Font.body).foregroundStyle(PT.Color.inkSecondary)
                Text(Rupee.format(viewModel.plan.total)).font(PT.Font.hero)
                Text("All of today's QR payments are in your bank right now.")
                    .font(PT.Font.caption).foregroundStyle(PT.Color.inkSecondary)
            }

            if viewModel.plan.total == 0 {
                PTCard {
                    Label("No earnings today", systemImage: "cloud.sun.fill").font(PT.Font.body)
                    Text("Nothing is moved. Bills due tomorrow will still be paid.")
                        .font(PT.Font.caption).foregroundStyle(PT.Color.inkSecondary)
                }
            } else {
                flowCard
                if viewModel.allBucketsFull {
                    Label("All buckets are full, so the bill share is 0%", systemImage: "checkmark.seal.fill")
                        .font(PT.Font.caption).foregroundStyle(PT.Color.success)
                }
                Text("One transfer per day: bank → Paytm Wallet. The wallet is loaded from your own bank account.")
                    .font(PT.Font.caption).foregroundStyle(PT.Color.inkSecondary)
            }
        }
    }

    private var flowCard: some View {
        PTCard {
            HStack(spacing: 6) {
                Image(systemName: MoneyPlace.bank.icon).foregroundStyle(PT.Color.bank)
                Text("From bank").font(PT.Font.micro).foregroundStyle(PT.Color.inkSecondary)
                Image(systemName: "arrow.right").font(.system(size: 10)).foregroundStyle(PT.Color.inkSecondary)
                Image(systemName: MoneyPlace.wallet.icon).foregroundStyle(PT.Color.wallet)
                Text("To wallet").font(PT.Font.micro).foregroundStyle(PT.Color.inkSecondary)
            }
            ForEach(viewModel.plan.allocations) { allocation in
                line(icon: allocation.icon, title: "\(allocation.name) bucket", detail: "For the bill", amount: allocation.amount, tint: PT.Color.navy)
            }
            line(icon: "cart.fill", title: "Ready to spend", detail: "Tomorrow's spending", amount: viewModel.plan.toSpend, tint: PT.Color.cyan)
            Divider()
            line(icon: MoneyPlace.bank.icon, title: "Stays in bank", detail: "Business stock and savings", amount: viewModel.plan.staysInBank, tint: PT.Color.inkSecondary)
        }
    }

    private func line(icon: String, title: String, detail: String, amount: Int, tint: Color) -> some View {
        HStack(spacing: PT.Space.m) {
            PTIconBadge(systemName: icon, tint: tint, background: tint.opacity(0.12), size: 34)
            TitleText(title: title, subtitle: detail, font: PT.Font.body.weight(.semibold))
            Spacer()
            Text(Rupee.format(amount)).font(PT.Font.headline)
        }
    }

    private func done(_ result: CloseDayResult) -> some View {
        VStack(alignment: .leading, spacing: PT.Space.l) {
            Image(systemName: "checkmark.circle.fill").font(.system(size: 56)).foregroundStyle(PT.Color.success)
            TitleText(title: "Day closed", subtitle: "Your bills are a little safer", font: PT.Font.title)
            if result.plan.movedToWallet > 0 {
                PTCard {
                    Text("\(Rupee.format(result.plan.bucketTotal)) to bills · \(Rupee.format(result.plan.toSpend)) for tomorrow · \(Rupee.format(result.plan.staysInBank)) stays in bank")
                        .font(PT.Font.body)
                }
            }
            if result.loanRepaid > 0 {
                Label("Kamai Advance repayment of \(Rupee.format(result.loanRepaid)) from bank", systemImage: "bolt.fill")
                    .font(PT.Font.caption).foregroundStyle(PT.Color.inkSecondary)
            }
            PTCard {
                Text("\(DateText.long(result.newDate)) · New day").font(PT.Font.headline)
                if result.paidBills.isEmpty {
                    Text("No bills due today").font(PT.Font.caption).foregroundStyle(PT.Color.inkSecondary)
                }
                ForEach(result.paidBills) { bill in
                    HStack {
                        Image(systemName: "checkmark.seal.fill").foregroundStyle(PT.Color.success)
                        Text("\(bill.bucketName) → \(bill.payee)").font(PT.Font.body)
                        Spacer()
                        Text(Rupee.format(bill.amount)).font(PT.Font.headline)
                    }
                    if bill.fromBank > 0 {
                        Text("Bucket \(Rupee.format(bill.fromBucket)) + bank \(Rupee.format(bill.fromBank))")
                            .font(PT.Font.caption).foregroundStyle(PT.Color.warning)
                    }
                }
            }
        }
    }
}

/// "Is this money you earned?": asked once per unknown sender. Personal money is never split.
struct IncomingConfirmView: View {
    let pending: PendingIncoming
    let answer: (_ isEarning: Bool, _ remember: Bool) -> Void
    @State private var remember = true

    var body: some View {
        VStack(alignment: .leading, spacing: PT.Space.l) {
            HStack(spacing: PT.Space.m) {
                PTIconBadge(systemName: "person.fill", size: 48)
                TitleText(title: "\(pending.sender) sent \(Rupee.format(pending.amount))", subtitle: "Received in your bank", font: PT.Font.title)
            }
            TitleText(title: "Is this money you earned?", subtitle: "Only earnings are split into bill buckets.")
            Toggle("Remember \(pending.sender)", isOn: $remember)
                .font(PT.Font.body).tint(PT.Color.cyan)
            HStack(spacing: PT.Space.s) {
                Button("No, personal") { answer(false, remember) }.buttonStyle(.ptSecondary)
                Button("Yes, earnings") { answer(true, remember) }.buttonStyle(.ptPrimary)
            }
        }
        .padding(PT.Space.l)
    }
}

/// Salaried users: the payday plan, shown the moment salary arrives.
struct PaydayPlanView: View {
    let plan: SplitPlan
    let apply: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: PT.Space.l) {
                Image(systemName: "party.popper.fill").font(.system(size: 40)).foregroundStyle(PT.Color.cyan)
                TitleText(title: "Your salary of \(Rupee.format(plan.total)) is here", subtitle: "Here's the plan for this month", font: PT.Font.title)
                PTCard {
                    Text("1 · BILLS FIRST").font(PT.Font.micro).foregroundStyle(PT.Color.inkSecondary)
                    ForEach(plan.allocations) { allocation in
                        row(allocation.icon, allocation.name, allocation.amount, PT.Color.navy)
                    }
                    Divider()
                    Text("2 · SPENDING FOR THE MONTH").font(PT.Font.micro).foregroundStyle(PT.Color.inkSecondary)
                    row("cart.fill", "Ready to spend", plan.toSpend, PT.Color.cyan)
                    Text("Safe daily amount: \(Rupee.format(plan.toSpend / 30)), paced to last 30 days")
                        .font(PT.Font.caption).foregroundStyle(PT.Color.inkSecondary)
                    Divider()
                    Text("3 · STAYS IN BANK").font(PT.Font.micro).foregroundStyle(PT.Color.inkSecondary)
                    row(MoneyPlace.bank.icon, "Extra and savings", plan.staysInBank, PT.Color.navy)
                }
                Button("Apply plan", action: apply).buttonStyle(.ptPrimary)
            }
            .padding(PT.Space.l)
        }
        .background(PT.Color.canvas)
    }

    private func row(_ icon: String, _ title: String, _ amount: Int, _ color: Color) -> some View {
        HStack {
            Image(systemName: icon).foregroundStyle(color).frame(width: 24)
            Text(title).font(PT.Font.body)
            Spacer()
            Text(Rupee.format(amount)).font(PT.Font.headline)
        }
    }
}
