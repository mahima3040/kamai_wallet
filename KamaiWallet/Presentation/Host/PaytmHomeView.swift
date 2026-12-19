import SwiftUI

/// A simplified Paytm home screen that hosts the Kamai feature.
/// Only Scan & Pay and the Kamai entry points are functional in the prototype.
struct PaytmHomeView: View {
    @Environment(WalletStore.self) private var store
    @State private var confirmSwitch: DemoAccount?

    private var isMerchant: Bool { store.account.type == .dailySeller }

    /// What Kamai's analysis found, used for the contextual nudge before setup.
    private var nudgeNote: String {
        let analysis = store.dependencies.analyzeHistory.execute(
            type: store.account.type, today: KamaiSetupViewModel.startDate(for: store.account.type))
        return analysis.shortfallNote
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: PT.Space.l) {
                header
                upiCard
                kamaiCard
                if isMerchant { businessCard }
                balancesCard
                billsGrid
                Text("Prototype · Paytm screens are simplified. Kamai is the feature being demonstrated.")
                    .font(PT.Font.micro).foregroundStyle(PT.Color.inkSecondary)
                    .frame(maxWidth: .infinity)
            }
            .padding(PT.Space.l)
        }
        .background(PT.Color.canvas)
        .toolbar(.hidden, for: .navigationBar)
        .confirmationDialog("Switch to \(confirmSwitch?.fullName ?? "")? Kamai demo data will be cleared.",
                            isPresented: Binding(get: { confirmSwitch != nil }, set: { if !$0 { confirmSwitch = nil } }),
                            titleVisibility: .visible) {
            Button("Switch account") { if let account = confirmSwitch { store.switchAccount(to: account) } }
        }
    }

    // MARK: Header

    private var header: some View {
        HStack(spacing: PT.Space.m) {
            Menu {
                Section("Demo accounts") {
                    accountButton(.merchant)
                    accountButton(.salaried)
                }
            } label: {
                HStack(spacing: PT.Space.s) {
                    Text(String(store.account.firstName.prefix(1)))
                        .font(PT.Font.headline).foregroundStyle(.white)
                        .frame(width: 40, height: 40)
                        .background(PT.Color.navy)
                        .clipShape(Circle())
                    VStack(alignment: .leading, spacing: 0) {
                        HStack(spacing: 4) {
                            Text("Hi, \(store.account.firstName)").font(PT.Font.headline).foregroundStyle(PT.Color.ink)
                            Image(systemName: "chevron.down").font(.system(size: 11, weight: .bold)).foregroundStyle(PT.Color.inkSecondary)
                        }
                        Text(store.account.role).font(PT.Font.caption).foregroundStyle(PT.Color.inkSecondary)
                    }
                }
            }
            .accessibilityHint("Switch demo account")
            Spacer()
            Text("paytm")
                .font(.system(size: 22, weight: .heavy, design: .rounded))
                .foregroundStyle(PT.Color.navy)
                + Text(" demo").font(PT.Font.micro).foregroundStyle(PT.Color.cyan)
        }
        .padding(.top, PT.Space.s)
    }

    private func accountButton(_ account: DemoAccount) -> some View {
        Button {
            if account != store.account { confirmSwitch = account }
        } label: {
            Label("\(account.fullName) · \(account.type == .dailySeller ? "Merchant" : "Salaried")",
                  systemImage: account == store.account ? "checkmark" : "person")
        }
    }

    // MARK: UPI money transfer

    private var upiCard: some View {
        PTCard {
            Text("UPI Money Transfer").font(PT.Font.headline)
            HStack(alignment: .top) {
                tile("qrcode.viewfinder", "Scan & Pay") {
                    if store.isKamaiOn { store.path.append(.pay) } else { store.showToast("Turn on Kamai to try payments in this demo") }
                }
                tile("iphone", "To Mobile") { notInDemo() }
                tile("building.columns", "To Bank A/c") { notInDemo() }
                tile("indianrupeesign.circle", "Balance & History") {
                    if store.isKamaiOn { store.path.append(.insights) } else { notInDemo() }
                }
            }
        }
    }

    private func tile(_ icon: String, _ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 52, height: 52)
                    .background(PT.Color.cyan)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                Text(title).font(PT.Font.micro).foregroundStyle(PT.Color.ink)
                    .multilineTextAlignment(.center).lineLimit(2)
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.plain)
    }

    // MARK: Kamai entry point

    @ViewBuilder private var kamaiCard: some View {
        if store.isKamaiOn {
            Button { store.path.append(.hub) } label: {
                VStack(alignment: .leading, spacing: PT.Space.m) {
                    HStack {
                        kamaiBadge
                        Spacer()
                        if store.shortfall != nil {
                            PTChip(text: "Needs attention", icon: "exclamationmark.triangle.fill",
                                   tint: PT.Color.warning, background: PT.Color.warningTint)
                        }
                        Image(systemName: "chevron.right").foregroundStyle(PT.Color.inkSecondary)
                    }
                    HStack(alignment: .bottom) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Safe to spend today").font(PT.Font.caption).foregroundStyle(PT.Color.inkSecondary)
                            Text(Rupee.format(store.safeToSpendToday)).font(PT.Font.amountLarge).foregroundStyle(PT.Color.ink)
                        }
                        Spacer()
                        VStack(alignment: .trailing, spacing: 2) {
                            Text("Bills ready").font(PT.Font.caption).foregroundStyle(PT.Color.inkSecondary)
                            Text("\(Rupee.format(store.bucketTotal)) of \(Rupee.format(store.bucketTargetTotal))")
                                .font(PT.Font.body.weight(.semibold)).foregroundStyle(PT.Color.navy)
                        }
                    }
                    PTProgressBar(value: Double(store.bucketTotal) / Double(max(store.bucketTargetTotal, 1)), height: 6)
                }
                .padding(PT.Space.l)
                .background(PT.Color.card)
                .clipShape(RoundedRectangle(cornerRadius: PT.Radius.large))
                .overlay(RoundedRectangle(cornerRadius: PT.Radius.large).stroke(PT.Color.cyan.opacity(0.4), lineWidth: 1))
            }
            .buttonStyle(.plain)
        } else {
            VStack(alignment: .leading, spacing: PT.Space.m) {
                HStack {
                    kamaiBadge
                    PTChip(text: "NEW", tint: .white, background: PT.Color.cyan)
                    Spacer()
                }
                if !nudgeNote.isEmpty {
                    Label(nudgeNote, systemImage: "exclamationmark.triangle.fill")
                        .font(PT.Font.caption.weight(.semibold)).foregroundStyle(PT.Color.warning)
                }
                Text(isMerchant
                     ? "Set aside money for rent and bills automatically, from every QR payment you receive."
                     : "Protect your bills the moment salary arrives, and know exactly what you can spend each day.")
                    .font(PT.Font.body).foregroundStyle(PT.Color.ink)
                Button("Set up Kamai · 1 minute") { store.showSetup = true }
                    .buttonStyle(.ptPrimary)
            }
            .padding(PT.Space.l)
            .background(LinearGradient(colors: [PT.Color.cyanTint, .white], startPoint: .topLeading, endPoint: .bottomTrailing))
            .clipShape(RoundedRectangle(cornerRadius: PT.Radius.large))
            .overlay(RoundedRectangle(cornerRadius: PT.Radius.large).stroke(PT.Color.cyan.opacity(0.4), lineWidth: 1))
        }
    }

    private var kamaiBadge: some View {
        HStack(spacing: PT.Space.s) {
            Image(systemName: "tray.full.fill").font(.system(size: 14, weight: .bold)).foregroundStyle(.white)
                .frame(width: 30, height: 30).background(PT.Color.navy).clipShape(RoundedRectangle(cornerRadius: 8))
            Text("Kamai Wallet").font(PT.Font.headline).foregroundStyle(PT.Color.navy)
        }
    }

    // MARK: Paytm for Business

    private var businessCard: some View {
        PTCard {
            HStack {
                TitleText(title: "Paytm for Business", subtitle: "Today's QR collections")
                Spacer()
                PTIconBadge(systemName: "speaker.wave.2.fill", size: 36)
            }
            HStack(alignment: .firstTextBaseline) {
                Text(Rupee.format(store.profile?.todayEarnings ?? 0)).font(PT.Font.amount)
                Text("settled to your bank").font(PT.Font.caption).foregroundStyle(PT.Color.inkSecondary)
            }
        }
    }

    // MARK: Balances

    private var balancesCard: some View {
        PTCard {
            Text("Balances").font(PT.Font.headline)
            balanceRow(.wallet, "Paytm Wallet",
                       store.isKamaiOn ? "Includes \(Rupee.format(store.bucketTotal)) in Kamai bill buckets" : "Full-KYC wallet",
                       store.walletTotal)
            Divider()
            balanceRow(.bank, "Bank account (UPI)", "Linked savings account",
                       store.profile?.bankBalance ?? (isMerchant ? 6_000 : 2_500))
        }
    }

    private func balanceRow(_ place: MoneyPlace, _ title: String, _ subtitle: String, _ amount: Int) -> some View {
        HStack(spacing: PT.Space.m) {
            PTIconBadge(systemName: place.icon, tint: place.color, background: place.color.opacity(0.12), size: 36)
            TitleText(title: title, subtitle: subtitle, font: PT.Font.body.weight(.semibold))
            Spacer()
            Text(Rupee.format(amount)).font(PT.Font.headline)
        }
    }

    // MARK: Recharge & bills (decorative)

    private var billsGrid: some View {
        let items = [("iphone", "Mobile Recharge"), ("bolt.fill", "Electricity"), ("house.fill", "Rent"),
                     ("flame.fill", "LPG Cylinder"), ("tv.fill", "DTH"), ("creditcard.fill", "Credit Card"),
                     ("car.fill", "FASTag"), ("banknote.fill", "Loan EMI")]
        return PTCard {
            Text("Recharge & Bill Payments").font(PT.Font.headline)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 4), spacing: PT.Space.m) {
                ForEach(items, id: \.1) { item in
                    Button { notInDemo() } label: {
                        VStack(spacing: 6) {
                            PTIconBadge(systemName: item.0, size: 44)
                            Text(item.1).font(PT.Font.micro).foregroundStyle(PT.Color.ink)
                                .multilineTextAlignment(.center).lineLimit(2)
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func notInDemo() { store.showToast("Not part of this prototype") }
}
