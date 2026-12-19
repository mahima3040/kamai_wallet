import Foundation

#if DEBUG
/// Debug-only launch arguments for screenshots and demo rehearsal, e.g.
///   -account salary   -seed 1   -scene slow   -screen buckets   -sheet close   -setup split
enum DebugLaunch {
    static func value(_ key: String) -> String? {
        let args = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(of: "-\(key)"), i + 1 < args.count else { return nil }
        return args[i + 1]
    }

    @MainActor
    static func apply(to store: WalletStore) {
        let deps = store.dependencies
        if let account = value("account") {
            store.switchAccount(to: account == "salary" ? .salaried : .merchant)
        }
        let type = store.account.type
        if value("seed") != nil {
            let start = KamaiSetupViewModel.startDate(for: type)
            let analysis = deps.analyzeHistory.execute(type: type, today: start)
            deps.completeSetup.execute(name: store.account.firstName, type: type,
                                       analysis: analysis, suggestions: analysis.suggestions,
                                       billRate: type == .dailySeller ? analysis.billRate : 1, startDate: start)
            if type == .dailySeller {
                deps.demo.simulateNormalDays(4)
                deps.demo.simulateSalesDay(total: 1_250)
                let grocery = Merchant(id: "kirana", name: "Sharma General Store", category: "Groceries", icon: "basket.fill")
                try? deps.payMerchant.execute(merchant: grocery, amount: 240, source: .wallet)
                let veg = Merchant(id: "sabzi", name: "Raju Vegetables", category: "Milk & vegetables", icon: "leaf.fill")
                try? deps.payMerchant.execute(merchant: veg, amount: 90, source: .wallet)
            }
            if value("scene") == "slow" { deps.demo.simulateSlowDays(3) }
            if type == .monthlySalary, value("scene") == "applied",
               case .payday(let plan) = deps.recordIncoming.execute(amount: analysis.monthlyIncome, source: .employer(name: "Green Heights Society")) {
                deps.applyPayday.execute(plan)
                for _ in 0..<9 { _ = deps.closeDay.execute() }
            }
        }
        store.refresh()
        if value("setup") != nil { store.showSetup = true }
        switch value("screen") {
        case "hub": store.path = [.hub]
        case "buckets": store.path = [.hub, .buckets]
        case "pay": store.path = [.hub, .pay]
        case "insights": store.path = [.hub, .insights]
        case "grow": store.path = [.hub, .grow]
        default: break
        }
    }
}
#endif
