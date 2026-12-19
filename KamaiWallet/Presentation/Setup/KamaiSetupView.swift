import SwiftUI

/// Kamai setup inside Paytm: feature intro with consent → analysis → insight → buckets → split → done.
struct KamaiSetupView: View {
    @State private var viewModel: KamaiSetupViewModel

    init(store: WalletStore) {
        _viewModel = State(initialValue: KamaiSetupViewModel(store: store))
    }

    var body: some View {
        VStack(spacing: 0) {
            SetupTopBar(viewModel: viewModel)
            Group {
                switch viewModel.step {
                case .intro: IntroStepView(viewModel: viewModel)
                case .analysing: AnalysingStepView(viewModel: viewModel)
                case .insight: InsightStepView(viewModel: viewModel)
                case .buckets: BucketSuggestionStepView(viewModel: viewModel)
                case .split: SplitStepView(viewModel: viewModel)
                case .done: DoneStepView(viewModel: viewModel)
                }
            }
            .transition(.asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity),
                                    removal: .move(edge: .leading).combined(with: .opacity)))
        }
        .background(PT.Color.canvas.ignoresSafeArea())
    }
}

// MARK: - Top bar

private struct SetupTopBar: View {
    var viewModel: KamaiSetupViewModel

    private var canGoBack: Bool { [.insight, .buckets, .split].contains(viewModel.step) }

    var body: some View {
        VStack(spacing: PT.Space.s) {
            HStack(spacing: PT.Space.m) {
                Button(action: viewModel.back) {
                    Image(systemName: "chevron.left").font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(PT.Color.navy).frame(width: 36, height: 36)
                }
                .opacity(canGoBack ? 1 : 0)
                .disabled(!canGoBack)
                .accessibilityLabel("Back")
                Spacer()
                Text("Set up Kamai Wallet").font(PT.Font.headline).foregroundStyle(PT.Color.ink)
                Spacer()
                Button {
                    if viewModel.step == .done { viewModel.openKamai() } else { viewModel.store.showSetup = false }
                } label: {
                    Image(systemName: "xmark").font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(PT.Color.inkSecondary).frame(width: 36, height: 36)
                }
                .accessibilityLabel("Close")
            }
            if viewModel.step != .done {
                PTProgressBar(value: viewModel.progress, height: 4)
            }
        }
        .padding(.horizontal, PT.Space.l)
        .padding(.vertical, PT.Space.s)
        .background(PT.Color.card)
    }
}

/// Shared layout: scrolling content with a pinned primary action.
private struct SetupPage<Content: View>: View {
    let buttonTitle: String
    var buttonEnabled: Bool = true
    let action: () -> Void
    @ViewBuilder var content: Content

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: PT.Space.l) { content }
                    .padding(PT.Space.l)
                    .padding(.bottom, PT.Space.xl)
            }
            Button(buttonTitle, action: action)
                .buttonStyle(.ptPrimary)
                .disabled(!buttonEnabled)
                .opacity(buttonEnabled ? 1 : 0.5)
                .padding(.horizontal, PT.Space.l)
                .padding(.vertical, PT.Space.s)
        }
    }
}

// MARK: - 1. Feature intro + consent

private struct IntroStepView: View {
    @Bindable var viewModel: KamaiSetupViewModel

    private var isSeller: Bool { viewModel.earnerType == .dailySeller }

    var body: some View {
        SetupPage(buttonTitle: "Continue", buttonEnabled: viewModel.consent, action: viewModel.next) {
            VStack(alignment: .leading, spacing: PT.Space.m) {
                Image(systemName: "tray.full.fill")
                    .font(.system(size: 30, weight: .semibold)).foregroundStyle(.white)
                    .frame(width: 64, height: 64)
                    .background(PT.headerGradient)
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                Text("Never be short on rent or bills").font(PT.Font.title)
                Text(isSeller
                     ? "Kamai sets aside a small share of every QR payment for your bills, inside your Paytm Wallet."
                     : "Kamai puts your bills aside the moment salary arrives, and shows how much you can spend each day.")
                    .font(PT.Font.body).foregroundStyle(PT.Color.inkSecondary)
            }

            PTCard {
                Text("HOW IT WORKS").font(PT.Font.micro).foregroundStyle(PT.Color.inkSecondary)
                howRow(1, "We study your Paytm payments", "Earnings, rent, bills and savings")
                howRow(2, "You confirm bill buckets", "Buckets live inside your Paytm Wallet")
                howRow(3, isSeller ? "A share of each earning fills them" : "Payday fills them first",
                       "Bills are paid automatically on the due date")
            }

            HStack(spacing: PT.Space.m) {
                Text(String(viewModel.store.account.firstName.prefix(1)))
                    .font(PT.Font.headline).foregroundStyle(.white)
                    .frame(width: 36, height: 36).background(PT.Color.navy).clipShape(Circle())
                TitleText(title: viewModel.store.account.fullName,
                          subtitle: "\(viewModel.store.account.role) · \(viewModel.store.account.phone)",
                          font: PT.Font.body.weight(.semibold))
                Spacer()
                PTChip(text: "KYC verified", icon: "checkmark.seal.fill", tint: PT.Color.success, background: PT.Color.successTint)
            }
            .padding(PT.Space.m)
            .background(PT.Color.card)
            .clipShape(RoundedRectangle(cornerRadius: PT.Radius.medium))

            Button { viewModel.consent.toggle() } label: {
                HStack(alignment: .top, spacing: PT.Space.m) {
                    Image(systemName: viewModel.consent ? "checkmark.square.fill" : "square")
                        .font(.system(size: 22)).foregroundStyle(viewModel.consent ? PT.Color.cyan : PT.Color.inkSecondary)
                    Text("I allow Kamai to analyse my Paytm payment history to suggest bill buckets. My data is not shared or sold, and I can turn this off anytime.")
                        .font(PT.Font.caption).foregroundStyle(PT.Color.ink).multilineTextAlignment(.leading)
                }
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(viewModel.consent ? .isSelected : [])
        }
    }

    private func howRow(_ number: Int, _ title: String, _ subtitle: String) -> some View {
        HStack(alignment: .top, spacing: PT.Space.m) {
            Text("\(number)").font(PT.Font.caption.weight(.bold)).foregroundStyle(PT.Color.blue)
                .frame(width: 26, height: 26).background(PT.Color.cyanTint).clipShape(Circle())
            TitleText(title: title, subtitle: subtitle, font: PT.Font.body.weight(.semibold))
        }
    }
}

// MARK: - 2. Analysing

private struct AnalysingStepView: View {
    var viewModel: KamaiSetupViewModel

    var body: some View {
        VStack(spacing: PT.Space.xl) {
            Spacer()
            ZStack {
                Circle().stroke(PT.Color.cyanTint, lineWidth: 10).frame(width: 120, height: 120)
                Circle()
                    .trim(from: 0, to: Double(viewModel.completedStages) / Double(viewModel.stages.count))
                    .stroke(PT.Color.cyan, style: StrokeStyle(lineWidth: 10, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .frame(width: 120, height: 120)
                Image(systemName: "sparkles").font(.system(size: 40)).foregroundStyle(PT.Color.navy)
            }
            TitleText(title: "Understanding your money…", subtitle: "Last 2 months of Paytm payments", font: PT.Font.title)
            VStack(alignment: .leading, spacing: PT.Space.m) {
                ForEach(viewModel.stages) { stage in
                    let done = viewModel.completedStages > stage.id
                    HStack(spacing: PT.Space.m) {
                        PTIconBadge(systemName: done ? "checkmark" : stage.icon,
                                    tint: done ? .white : PT.Color.blue,
                                    background: done ? PT.Color.success : PT.Color.cyanTint, size: 36)
                        Text(stage.title).font(PT.Font.body.weight(.semibold))
                        Spacer()
                        if !done && viewModel.completedStages == stage.id { ProgressView() }
                    }
                }
            }
            .padding(PT.Space.l)
            .background(PT.Color.card)
            .clipShape(RoundedRectangle(cornerRadius: PT.Radius.large))
            Spacer()
        }
        .padding(PT.Space.l)
    }
}

// MARK: - 3. Insight (the light alert)

private struct InsightStepView: View {
    var viewModel: KamaiSetupViewModel

    var body: some View {
        if let analysis = viewModel.analysis {
            SetupPage(buttonTitle: "See suggested buckets", action: viewModel.next) {
                TitleText(title: "\(viewModel.name), here's your month", subtitle: "Average of the last 2 months", font: PT.Font.title)

                if analysis.lastShortfall > 0 {
                    HStack(alignment: .top, spacing: PT.Space.m) {
                        Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(PT.Color.warning)
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Month-end crunch likely").font(PT.Font.headline)
                            Text(analysis.shortfallNote).font(PT.Font.body)
                            Text("Kamai can prevent this from next month.").font(PT.Font.caption).foregroundStyle(PT.Color.inkSecondary)
                        }
                    }
                    .padding(PT.Space.l)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(PT.Color.warningTint)
                    .clipShape(RoundedRectangle(cornerRadius: PT.Radius.large))
                }

                PTCard {
                    Text("EVERY MONTH").font(PT.Font.micro).foregroundStyle(PT.Color.inkSecondary)
                    stat("Earnings", viewModel.earnerType == .dailySeller ? "QR collections" : "Salary",
                         analysis.monthlyIncome, PT.Color.success, "arrow.down.circle.fill")
                    Divider()
                    stat("Essential bills", "Rent, bills, money home", analysis.monthlyBills, PT.Color.navy, "doc.text.fill")
                    stat("Household spending", "Groceries, milk, medicine…", analysis.monthlyHousehold, PT.Color.cyan, "cart.fill")
                    if analysis.monthlyBusiness > 0 {
                        stat("Business stock", "Wholesale purchases", analysis.monthlyBusiness, PT.Color.blue, "shippingbox.fill")
                    }
                    stat("Savings & investments", nil, analysis.monthlyInvested, PT.Color.savings, "leaf.fill")
                }

                HStack(alignment: .top, spacing: PT.Space.m) {
                    Image(systemName: "sparkles").foregroundStyle(PT.Color.cyan)
                    TitleText(title: analysis.headline, subtitle: analysis.headlineDetail, font: PT.Font.body.weight(.semibold))
                }
                .padding(PT.Space.l)
                .background(PT.Color.cyanTint)
                .clipShape(RoundedRectangle(cornerRadius: PT.Radius.large))
            }
        }
    }

    private func stat(_ title: String, _ subtitle: String?, _ amount: Int, _ color: Color, _ icon: String) -> some View {
        HStack(spacing: PT.Space.m) {
            PTIconBadge(systemName: icon, tint: color, background: color.opacity(0.12), size: 34)
            TitleText(title: title, subtitle: subtitle, font: PT.Font.body.weight(.semibold))
            Spacer()
            Text(Rupee.format(amount)).font(PT.Font.headline).foregroundStyle(amount == 0 ? PT.Color.inkSecondary : PT.Color.ink)
        }
    }
}

// MARK: - 4. Bucket suggestions

private struct BucketSuggestionStepView: View {
    @Bindable var viewModel: KamaiSetupViewModel
    @State private var editing: BucketSuggestion?

    var body: some View {
        SetupPage(buttonTitle: "Confirm buckets", buttonEnabled: viewModel.selectedBills > 0, action: viewModel.next) {
            TitleText(title: "Bills we found", subtitle: "Turn on the ones you want protected. Tap an amount to change it.", font: PT.Font.title)
            VStack(spacing: 0) {
                ForEach(viewModel.suggestions) { suggestion in
                    row(suggestion)
                    if suggestion.id != viewModel.suggestions.last?.id { Divider().padding(.leading, 64) }
                }
            }
            .background(PT.Color.card)
            .clipShape(RoundedRectangle(cornerRadius: PT.Radius.large))

            HStack {
                TitleText(title: "Protected every month", font: PT.Font.body)
                Spacer()
                Text(Rupee.format(viewModel.selectedBills)).font(PT.Font.amount).foregroundStyle(PT.Color.navy)
            }
            .padding(PT.Space.l)
            .background(PT.Color.navyTint)
            .clipShape(RoundedRectangle(cornerRadius: PT.Radius.large))

            Label("Billers on Paytm are paid by autopay. Rent and money home go to pre-registered beneficiaries.",
                  systemImage: "info.circle")
                .font(PT.Font.caption).foregroundStyle(PT.Color.inkSecondary)
        }
        .sheet(item: $editing) { suggestion in
            AmountEditSheet(title: suggestion.name, amount: suggestion.monthlyAmount) { amount in
                viewModel.setAmount(amount, for: suggestion)
            }
            .presentationDetents([.height(300)])
        }
    }

    private func row(_ s: BucketSuggestion) -> some View {
        HStack(spacing: PT.Space.m) {
            PTIconBadge(systemName: s.icon, tint: s.selected ? PT.Color.navy : PT.Color.inkSecondary,
                        background: s.selected ? PT.Color.navyTint : PT.Color.canvas)
            VStack(alignment: .leading, spacing: 2) {
                Text(s.name).font(PT.Font.body.weight(.semibold)).foregroundStyle(PT.Color.ink)
                Text("Due \(DateText.ordinal(s.dueDay)) · \(s.payout == .billAutopay ? "Autopay" : s.detail)")
                    .font(PT.Font.caption).foregroundStyle(PT.Color.inkSecondary).lineLimit(1)
            }
            Spacer()
            Button(Rupee.format(s.monthlyAmount)) { editing = s }
                .font(PT.Font.body.weight(.semibold))
                .foregroundStyle(PT.Color.blue)
                .accessibilityHint("Edit amount")
            Toggle("Protect \(s.name)", isOn: Binding(get: { s.selected }, set: { _ in viewModel.toggle(s) }))
                .labelsHidden()
                .tint(PT.Color.cyan)
        }
        .padding(PT.Space.m)
    }
}

// MARK: - 5. Split: the three places

private struct SplitStepView: View {
    @Bindable var viewModel: KamaiSetupViewModel
    @State private var showWhy = false

    private var isSeller: Bool { viewModel.earnerType == .dailySeller }

    var body: some View {
        SetupPage(buttonTitle: "Turn on Kamai", action: viewModel.turnOn) {
            TitleText(title: isSeller ? "From every ₹100 you earn" : "When your \(Rupee.format(viewModel.exampleAmount)) salary arrives",
                      subtitle: "Money is moved from your bank to your Paytm Wallet", font: PT.Font.title)

            VStack(spacing: PT.Space.s) {
                placeRow(.wallet, "Bill buckets", "Rent, electricity, money home · locked until due", viewModel.exampleBills, PT.Color.navy)
                placeRow(.wallet, "Ready to spend", isSeller ? "Tomorrow's household spending" : "This month's spending, paced daily", viewModel.exampleSpend, PT.Color.cyan)
                placeRow(.bank, "Stays in bank", isSeller ? "Business stock and savings" : "Extra and savings", viewModel.exampleBank, PT.Color.navy.opacity(0.5))
            }

            if isSeller, let analysis = viewModel.analysis {
                PTCard {
                    HStack {
                        TitleText(title: "Share for bills", subtitle: "Of each earning", font: PT.Font.body.weight(.semibold))
                        Spacer()
                        Text(Rupee.percent(viewModel.billRate)).font(PT.Font.amount).foregroundStyle(PT.Color.navy)
                    }
                    Slider(value: $viewModel.billRate, in: viewModel.minimumBillRate...0.6, step: 0.05)
                        .tint(PT.Color.navy)
                        .accessibilityLabel("Share for bills")
                    Text("\(Rupee.format(viewModel.selectedBills)) bills ÷ \(Rupee.format(analysis.monthlyIncome)) earnings = \(Rupee.percent(viewModel.exactBillRate)), rounded up as a buffer for slow days.")
                        .font(PT.Font.caption).foregroundStyle(PT.Color.inkSecondary)
                    SplitBar(bills: viewModel.billRate, spend: viewModel.spendRate)
                }
            }

            DisclosureGroup(isExpanded: $showWhy) {
                VStack(alignment: .leading, spacing: PT.Space.s) {
                    why("The wallet holds only this month's money: bills plus a few days of spending.")
                    why("Business money stays in your bank. It earns interest and has no wallet limits.")
                    why("Once all buckets are full, the bill share drops to 0%.")
                    why("The share is recalculated every week from your real earnings.")
                }
                .padding(.top, PT.Space.s)
            } label: {
                Text("Why not keep everything in the wallet?")
                    .font(PT.Font.caption.weight(.semibold)).foregroundStyle(PT.Color.blue)
            }
            .padding(PT.Space.m)
            .background(PT.Color.card)
            .clipShape(RoundedRectangle(cornerRadius: PT.Radius.medium))
        }
    }

    private func placeRow(_ place: MoneyPlace, _ title: String, _ detail: String, _ amount: Int, _ color: Color) -> some View {
        HStack(spacing: PT.Space.m) {
            RoundedRectangle(cornerRadius: 3).fill(color).frame(width: 6, height: 44)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Image(systemName: place.icon).font(.system(size: 11)).foregroundStyle(place.color)
                    Text(place.title.uppercased()).font(PT.Font.micro).foregroundStyle(place.color)
                }
                Text(title).font(PT.Font.headline).foregroundStyle(PT.Color.ink)
                Text(detail).font(PT.Font.caption).foregroundStyle(PT.Color.inkSecondary)
            }
            Spacer()
            Text(Rupee.format(amount)).font(PT.Font.amount).foregroundStyle(PT.Color.ink)
                .contentTransition(.numericText())
        }
        .padding(PT.Space.m)
        .background(PT.Color.card)
        .clipShape(RoundedRectangle(cornerRadius: PT.Radius.medium))
        .animation(.snappy, value: amount)
    }

    private func why(_ text: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "checkmark").font(.system(size: 12, weight: .bold)).foregroundStyle(PT.Color.success)
            Text(text).font(PT.Font.caption)
        }
    }
}

// MARK: - 6. Done

private struct DoneStepView: View {
    var viewModel: KamaiSetupViewModel

    var body: some View {
        SetupPage(buttonTitle: "Go to Kamai", action: viewModel.openKamai) {
            Spacer(minLength: PT.Space.xl)
            Image(systemName: "checkmark.circle.fill").font(.system(size: 64)).foregroundStyle(PT.Color.success)
            TitleText(title: "Kamai is on", subtitle: "You'll find it on your Paytm home screen", font: PT.Font.title)
            PTCard {
                done("\(viewModel.suggestions.filter(\.selected).count) bill buckets created in your Paytm Wallet")
                done(viewModel.earnerType == .dailySeller
                     ? "\(Rupee.percent(viewModel.billRate)) of each earning goes to bills when you close the day"
                     : "On payday, bills are set aside first")
                done("Bills are paid automatically on their due dates")
                done("We'll alert you early if a bill might fall short")
            }
        }
    }

    private func done(_ text: String) -> some View {
        HStack(alignment: .top, spacing: PT.Space.m) {
            Image(systemName: "checkmark").font(.system(size: 13, weight: .bold)).foregroundStyle(PT.Color.success)
            Text(text).font(PT.Font.body)
        }
    }
}

// MARK: - Amount edit sheet (shared)

struct AmountEditSheet: View {
    let title: String
    @State var amount: Int
    let save: (Int) -> Void
    @Environment(\.dismiss) private var dismiss

    init(title: String, amount: Int, save: @escaping (Int) -> Void) {
        self.title = title
        _amount = State(initialValue: amount)
        self.save = save
    }

    var body: some View {
        VStack(alignment: .leading, spacing: PT.Space.l) {
            Text("\(title) · per month").font(PT.Font.title)
            TextField("Amount", value: $amount, format: .number)
                .keyboardType(.numberPad)
                .font(PT.Font.amountLarge)
                .padding(PT.Space.m)
                .background(PT.Color.canvas)
                .clipShape(RoundedRectangle(cornerRadius: PT.Radius.medium))
            Button("Save") {
                save(amount)
                dismiss()
            }
            .buttonStyle(.ptPrimary)
        }
        .padding(PT.Space.l)
    }
}
