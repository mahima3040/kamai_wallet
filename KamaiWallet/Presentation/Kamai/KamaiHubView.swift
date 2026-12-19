import SwiftUI

/// The Kamai feature screen inside Paytm. Answers "how much can I spend today, and are my bills safe?"
struct KamaiHubView: View {
    @Environment(WalletStore.self) private var store
    @State private var viewModel: KamaiHubViewModel

    init(store: WalletStore) {
        _viewModel = State(initialValue: KamaiHubViewModel(store: store))
    }

    var body: some View {
        ScrollView {
            VStack(spacing: PT.Space.l) {
                header
                VStack(spacing: PT.Space.l) {
                    quickLinks
                    if let alert = viewModel.visibleAlert { alertCard(alert) }
                    if viewModel.isSeller { todayEarningsCard } else if viewModel.paydayPending { paydayCard }
                    threePlaces
                    bucketsPreview
                    recentActivity
                }
                .padding(.horizontal, PT.Space.l)
            }
            .padding(.bottom, PT.Space.xl)
        }
        .background(PT.Color.canvas)
        .navigationTitle("Kamai Wallet")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(PT.Color.navy, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button { viewModel.sheet = .demo } label: { Label("Demo controls", systemImage: "wand.and.stars") }
                    Button(role: .destructive) { viewModel.confirmTurnOff = true } label: {
                        Label("Turn off Kamai", systemImage: "power")
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
                .accessibilityLabel("More options")
            }
        }
        .confirmationDialog("Turn off Kamai? All bucket money goes back to your bank.",
                            isPresented: $viewModel.confirmTurnOff, titleVisibility: .visible) {
            Button("Turn off", role: .destructive) { store.turnOffKamai() }
        }
        .sheet(item: $viewModel.sheet) { sheet in
            switch sheet {
            case .closeDay:
                CloseDayView(viewModel: CloseDayViewModel(store: store))
            case .incoming(let pending):
                IncomingConfirmView(pending: pending) { isEarning, remember in
                    viewModel.confirmIncoming(pending, isEarning: isEarning, remember: remember)
                }
                .presentationDetents([.medium])
            case .payday(let plan):
                PaydayPlanView(plan: plan, apply: { viewModel.applyPayday(plan) })
            case .advance(let offer):
                AdvanceOfferView(offer: offer, accept: { viewModel.acceptAdvance(offer) })
            case .demo:
                DemoPanelView(hubViewModel: viewModel)
                    .presentationDetents([.medium, .large])
            }
        }
    }

    // MARK: Header: the one number that matters

    private var header: some View {
        VStack(alignment: .leading, spacing: PT.Space.l) {
            if let date = viewModel.profile?.simulatedDate {
                Text(DateText.long(date)).font(PT.Font.caption).foregroundStyle(.white.opacity(0.75))
            }
            VStack(alignment: .leading, spacing: 4) {
                Text("Safe to spend today").font(PT.Font.body.weight(.medium)).foregroundStyle(.white.opacity(0.9))
                Text(Rupee.format(store.safeToSpendToday))
                    .font(PT.Font.hero).foregroundStyle(.white)
                    .contentTransition(.numericText())
                    .animation(.snappy, value: store.safeToSpendToday)
                Text(viewModel.spendCaption).font(PT.Font.caption).foregroundStyle(.white.opacity(0.75))
            }
            .accessibilityElement(children: .combine)

            HStack(spacing: PT.Space.s) {
                Button { store.path.append(.pay) } label: {
                    Label("Scan & Pay", systemImage: "qrcode.viewfinder")
                        .font(PT.Font.body.weight(.semibold))
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(.white)
                        .foregroundStyle(PT.Color.navy)
                        .clipShape(RoundedRectangle(cornerRadius: PT.Radius.medium))
                }
                if viewModel.isSeller {
                    Button { viewModel.sheet = .closeDay } label: {
                        Label("Close the day", systemImage: "moon.stars.fill")
                            .font(PT.Font.body.weight(.semibold))
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .background(PT.Color.cyan)
                            .foregroundStyle(.white)
                            .clipShape(RoundedRectangle(cornerRadius: PT.Radius.medium))
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, PT.Space.l)
        .padding(.top, PT.Space.m)
        .padding(.bottom, PT.Space.xl)
        .background(PT.headerGradient)
        .clipShape(UnevenRoundedRectangle(bottomLeadingRadius: 24, bottomTrailingRadius: 24))
    }

    // MARK: Quick links (feature sections)

    private var quickLinks: some View {
        HStack(spacing: PT.Space.s) {
            link("tray.2.fill", "Buckets", .buckets)
            link("chart.bar.fill", "Insights", .insights)
            link("leaf.fill", "Grow", .grow)
        }
    }

    private func link(_ icon: String, _ title: String, _ route: KamaiRoute) -> some View {
        Button { store.path.append(route) } label: {
            HStack(spacing: 6) {
                Image(systemName: icon).foregroundStyle(PT.Color.blue)
                Text(title).font(PT.Font.caption.weight(.semibold)).foregroundStyle(PT.Color.ink)
            }
            .frame(maxWidth: .infinity, minHeight: 40)
            .background(PT.Color.card)
            .clipShape(RoundedRectangle(cornerRadius: PT.Radius.medium))
            .shadow(color: .black.opacity(0.04), radius: 4, y: 1)
        }
        .buttonStyle(.plain)
    }

    // MARK: Bank · Wallet · Savings

    private var threePlaces: some View {
        VStack(alignment: .leading, spacing: PT.Space.s) {
            PTSectionHeader(title: "Where your money is")
            HStack(spacing: PT.Space.s) {
                MoneyPlaceTile(place: .bank, amount: viewModel.profile?.bankBalance ?? 0,
                               caption: viewModel.isSeller ? "Business + extra" : "Extra")
                MoneyPlaceTile(place: .wallet, amount: store.walletTotal, caption: "Bills \(Rupee.format(store.bucketTotal)) + spending")
                MoneyPlaceTile(place: .savings, amount: viewModel.profile?.savingsBalance ?? 0, caption: "Growing")
            }
        }
    }

    // MARK: Light alert

    private func alertCard(_ alert: ShortfallAlert) -> some View {
        VStack(alignment: .leading, spacing: PT.Space.m) {
            HStack(alignment: .top, spacing: PT.Space.m) {
                Image(systemName: "cloud.drizzle.fill").font(.system(size: 22)).foregroundStyle(PT.Color.warning)
                VStack(alignment: .leading, spacing: 4) {
                    Text(alert.bucketID == nil
                         ? "You may be \(Rupee.format(alert.shortfall)) short"
                         : "\(alert.bucketName) may be \(Rupee.format(alert.shortfall)) short")
                        .font(PT.Font.headline).foregroundStyle(PT.Color.ink)
                    Text(alert.bucketID == nil
                         ? "\(alert.daysLeft) days until salary at your current spending."
                         : "Due \(DateText.short(alert.dueDate)), in \(alert.daysLeft) days. At this pace the bucket won't fill in time.")
                        .font(PT.Font.caption).foregroundStyle(PT.Color.inkSecondary)
                }
                Spacer(minLength: 0)
                Button { viewModel.dismissAlert(alert) } label: {
                    Image(systemName: "xmark").font(.system(size: 12, weight: .bold)).foregroundStyle(PT.Color.inkSecondary)
                }
                .accessibilityLabel("Dismiss")
            }
            HStack(spacing: PT.Space.s) {
                Button("See Kamai Advance") { viewModel.openAdvance(for: alert) }
                    .buttonStyle(PTPrimaryButtonStyle(color: PT.Color.navy))
                Button("I'll spend less") { viewModel.dismissAlert(alert) }
                    .buttonStyle(.ptSecondary)
            }
        }
        .padding(PT.Space.l)
        .background(PT.Color.warningTint)
        .clipShape(RoundedRectangle(cornerRadius: PT.Radius.large))
        .transition(.scale(scale: 0.95).combined(with: .opacity))
    }

    // MARK: Seller: today's earnings

    private var todayEarningsCard: some View {
        PTCard {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Today's earnings").font(PT.Font.caption).foregroundStyle(PT.Color.inkSecondary)
                    Text(Rupee.format(viewModel.profile?.todayEarnings ?? 0)).font(PT.Font.amountLarge)
                        .contentTransition(.numericText())
                    Text("\(viewModel.todayPaymentsCount) QR payments · settled to bank").font(PT.Font.caption).foregroundStyle(PT.Color.inkSecondary)
                }
                Spacer()
                PTIconBadge(systemName: "qrcode", size: 52)
            }
            HStack(spacing: PT.Space.s) {
                Text("Demo:").font(PT.Font.micro).foregroundStyle(PT.Color.inkSecondary)
                ForEach([50, 100, 200], id: \.self) { amount in
                    Button("+\(Rupee.format(amount))") { viewModel.receiveQR(amount) }
                        .font(PT.Font.caption.weight(.semibold))
                        .padding(.horizontal, 10).padding(.vertical, 6)
                        .background(PT.Color.successTint)
                        .foregroundStyle(PT.Color.success)
                        .clipShape(Capsule())
                }
            }
            Button { viewModel.sheet = .closeDay } label: {
                HStack {
                    Image(systemName: "moon.stars.fill")
                    Text("Close the day")
                    Spacer()
                    Text("Fill bills + tomorrow's spending").font(PT.Font.caption)
                    Image(systemName: "chevron.right")
                }
                .padding(.horizontal, PT.Space.l)
            }
            .buttonStyle(.ptPrimary)
        }
    }

    // MARK: Salaried: payday

    private var paydayCard: some View {
        PTCard {
            HStack(alignment: .top, spacing: PT.Space.m) {
                PTIconBadge(systemName: "calendar.badge.checkmark", tint: PT.Color.success, background: PT.Color.successTint, size: 48)
                VStack(alignment: .leading, spacing: 4) {
                    Text("It's payday").font(PT.Font.headline)
                    Text("When salary arrives, bills are set aside first, then your spending money for the month.")
                        .font(PT.Font.caption).foregroundStyle(PT.Color.inkSecondary)
                }
            }
            Button("Salary of \(Rupee.format(viewModel.profile?.monthlySalary ?? 0)) arrives (demo)") { viewModel.receiveSalary() }
                .buttonStyle(.ptPrimary)
        }
    }

    // MARK: Buckets preview

    private var bucketsPreview: some View {
        VStack(alignment: .leading, spacing: PT.Space.s) {
            PTSectionHeader(title: "Bill buckets", subtitle: "In your wallet, locked until due",
                            action: ("See all", { store.path.append(.buckets) }))
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: PT.Space.s) {
                    ForEach(store.buckets) { bucket in
                        BucketMiniCard(bucket: bucket, today: viewModel.profile?.simulatedDate ?? Date())
                            .onTapGesture { store.path.append(.buckets) }
                    }
                }
            }
        }
    }

    // MARK: Recent

    private var recentActivity: some View {
        VStack(alignment: .leading, spacing: PT.Space.s) {
            PTSectionHeader(title: "Recent activity", action: ("See all", { store.path.append(.insights) }))
            PTCard(padding: PT.Space.m) {
                let recent = store.transactions.prefix(5)
                if recent.isEmpty {
                    Text("No activity yet").font(PT.Font.caption).foregroundStyle(PT.Color.inkSecondary)
                }
                ForEach(Array(recent)) { TransactionRow(transaction: $0) }
            }
        }
    }
}

struct BucketMiniCard: View {
    let bucket: Bucket
    let today: Date

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                PTIconBadge(systemName: bucket.icon, tint: PT.Color.navy, background: PT.Color.navyTint, size: 30)
                Spacer()
                if bucket.isFull {
                    Image(systemName: "checkmark.seal.fill").foregroundStyle(PT.Color.success)
                }
            }
            Text(bucket.name).font(PT.Font.body.weight(.semibold)).foregroundStyle(PT.Color.ink).lineLimit(1)
            Text("\(Rupee.format(bucket.balance)) / \(Rupee.format(bucket.target))")
                .font(PT.Font.caption).foregroundStyle(PT.Color.inkSecondary)
            PTProgressBar(value: bucket.progress, tint: bucket.isFull ? PT.Color.success : PT.Color.cyan, height: 6)
            if bucket.isPaid(inMonthOf: today) && !bucket.isFull {
                Label("Paid this month", systemImage: "checkmark").font(PT.Font.micro).foregroundStyle(PT.Color.success)
            } else {
                Text("Due in \(DateMath.daysUntil(dueDay: bucket.dueDay, from: today)) days")
                    .font(PT.Font.micro).foregroundStyle(PT.Color.inkSecondary)
            }
        }
        .padding(PT.Space.m)
        .frame(width: 140)
        .background(PT.Color.card)
        .clipShape(RoundedRectangle(cornerRadius: PT.Radius.large))
        .accessibilityElement(children: .combine)
    }
}
