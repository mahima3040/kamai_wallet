import SwiftUI
import Observation

/// Screens inside the Paytm app that belong to the Kamai feature.
enum KamaiRoute: Hashable {
    case hub, buckets, insights, grow, pay
}

/// A demo Paytm account. In the real app Paytm already knows whether the user is a
/// merchant (business QR) or a salaried user, so Kamai never asks.
struct DemoAccount: Equatable {
    let type: EarnerType
    let fullName: String
    let firstName: String
    let role: String
    let phone: String

    static let merchant = DemoAccount(type: .dailySeller, fullName: "Ramesh Kumar", firstName: "Ramesh",
                                      role: "Paytm for Business · Tea stall", phone: "98XXX XX210")
    static let salaried = DemoAccount(type: .monthlySalary, fullName: "Sunita Devi", firstName: "Sunita",
                                      role: "Salary account · Housekeeping staff", phone: "97XXX XX485")

    static func forType(_ type: EarnerType) -> DemoAccount { type == .dailySeller ? .merchant : .salaried }
}

/// Shared, observable snapshot of the wallet, reloaded from the repository after every action.
/// Feature ViewModels call use cases and then `refresh()`, so every screen stays in sync.
@MainActor
@Observable
final class WalletStore {
    let dependencies: AppDependencies

    private(set) var profile: UserProfile?
    private(set) var buckets: [Bucket] = []
    private(set) var transactions: [WalletTransaction] = []
    private(set) var shortfall: ShortfallAlert?
    var toast: String?

    /// Navigation inside the Paytm host app.
    var path: [KamaiRoute] = []
    var showSetup = false

    var account: DemoAccount {
        didSet { UserDefaults.standard.set(account.type.rawValue, forKey: "demoAccount") }
    }

    @ObservationIgnored private var toastTask: Task<Void, Never>?

    init(dependencies: AppDependencies) {
        self.dependencies = dependencies
        let saved = UserDefaults.standard.string(forKey: "demoAccount").flatMap(EarnerType.init(rawValue:))
        account = DemoAccount.forType(saved ?? .dailySeller)
        refresh()
        if let profile { account = DemoAccount.forType(profile.earnerType) }
    }

    var isKamaiOn: Bool { profile?.setupComplete == true }

    func refresh() {
        let repo = dependencies.repository
        profile = repo.loadProfile()
        buckets = repo.loadBuckets()
        transactions = repo.loadTransactions(limit: 200)
        if let profile, profile.setupComplete {
            shortfall = ShortfallForecaster.check(profile: profile, buckets: buckets)
        } else {
            shortfall = nil
        }
    }

    func showToast(_ message: String) {
        toastTask?.cancel()
        toast = message
        toastTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(2.4))
            guard !Task.isCancelled else { return }
            self?.toast = nil
        }
    }

    /// Switch demo account: clears Kamai data and returns to the Paytm home.
    func switchAccount(to account: DemoAccount) {
        dependencies.repository.resetAll()
        self.account = account
        path = []
        refresh()
    }

    func turnOffKamai() {
        dependencies.repository.resetAll()
        path = []
        refresh()
        showToast("Kamai turned off. All money is back in your bank.")
    }

    // MARK: Derived values used across screens

    var bucketTotal: Int { buckets.reduce(0) { $0 + $1.balance } }
    var bucketTargetTotal: Int { buckets.reduce(0) { $0 + $1.target } }
    var walletTotal: Int { bucketTotal + (profile?.spendBalance ?? 0) }

    /// "Safe to spend today": the single number the user looks at.
    var safeToSpendToday: Int {
        guard let profile else { return 0 }
        switch profile.earnerType {
        case .dailySeller:
            // Ready to spend is refilled every evening; spread it over two days for safety.
            return min(profile.spendBalance, max(profile.spendBalance / 2, Int(Double(profile.expectedDailyEarning) * profile.spendRate)))
        case .monthlySalary:
            return profile.spendBalance / DateMath.daysUntilPayday(from: profile.simulatedDate)
        }
    }
}
