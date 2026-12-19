import SwiftUI
import Observation

@MainActor
@Observable
final class KamaiHubViewModel {
    enum Sheet: Identifiable {
        case closeDay
        case incoming(PendingIncoming)
        case payday(SplitPlan)
        case advance(LoanOffer)
        case demo

        var id: String {
            switch self {
            case .closeDay: return "close"
            case .incoming(let p): return "in-\(p.id)"
            case .payday: return "payday"
            case .advance: return "advance"
            case .demo: return "demo"
            }
        }
    }

    let store: WalletStore
    private var deps: AppDependencies { store.dependencies }

    var sheet: Sheet?
    var dismissedAlertID: String?
    var confirmTurnOff = false

    init(store: WalletStore) {
        self.store = store
        #if DEBUG
        switch DebugLaunch.value("sheet") {
        case "close": sheet = .closeDay
        case "demo": sheet = .demo
        case "advance": if let alert = store.shortfall { sheet = .advance(deps.advance.offer(for: alert)) }
        case "incoming": sheet = .incoming(PendingIncoming(amount: 2_000, sender: "Sister"))
        case "payday":
            if let profile = store.profile {
                sheet = .payday(SplitCalculator.payday(salary: profile.monthlySalary, profile: profile, buckets: store.buckets))
            }
        default: break
        }
        #endif
    }

    // MARK: Derived

    var profile: UserProfile? { store.profile }
    var isSeller: Bool { profile?.earnerType == .dailySeller }

    var visibleAlert: ShortfallAlert? {
        guard let alert = store.shortfall, alert.id != dismissedAlertID else { return nil }
        return alert
    }

    var todayPaymentsCount: Int {
        guard let profile else { return 0 }
        let day = DateMath.calendar.startOfDay(for: profile.simulatedDate)
        return store.transactions.filter {
            $0.kind == .earning && DateMath.calendar.startOfDay(for: $0.date) == day
        }.count
    }

    var paydayPending: Bool {
        guard let profile, !isSeller else { return false }
        return store.bucketTotal == 0 && profile.spendBalance == 0 && store.buckets.contains { !$0.isPaid(inMonthOf: profile.simulatedDate) }
    }

    var spendCaption: String {
        guard let profile else { return "" }
        if isSeller {
            return "\(Rupee.format(profile.spendBalance)) in Ready to spend · refilled every evening"
        }
        let days = DateMath.daysUntilPayday(from: profile.simulatedDate)
        return "\(Rupee.format(profile.spendBalance)) ÷ \(days) days until salary"
    }

    // MARK: Intents

    func receiveQR(_ amount: Int) {
        _ = deps.recordIncoming.execute(amount: amount, source: .businessQR(customer: "Customer"))
        store.refresh()
        store.showToast("Received \(Rupee.format(amount)) · in your bank")
    }

    func receiveFromFamily(amount: Int, sender: String) {
        let outcome = deps.recordIncoming.execute(amount: amount, source: .person(name: sender))
        switch outcome {
        case .needsConfirmation(let pending): sheet = .incoming(pending)
        default:
            store.refresh()
            store.showToast("Money from \(sender) kept in bank · not split")
        }
    }

    func confirmIncoming(_ pending: PendingIncoming, isEarning: Bool, remember: Bool) {
        deps.recordIncoming.confirm(pending, isEarning: isEarning, remember: remember)
        sheet = nil
        store.refresh()
        store.showToast(isEarning ? "Added to today's earnings" : "Personal money · won't be split")
    }

    func receiveSalary() {
        guard let profile else { return }
        if case .payday(let plan) = deps.recordIncoming.execute(amount: profile.monthlySalary, source: .employer(name: "Green Heights Society")) {
            store.refresh()
            sheet = .payday(plan)
        }
    }

    func applyPayday(_ plan: SplitPlan) {
        deps.applyPayday.execute(plan)
        sheet = nil
        store.refresh()
        store.showToast("Bills protected · spending money is in your wallet")
    }

    func openAdvance(for alert: ShortfallAlert) {
        sheet = .advance(deps.advance.offer(for: alert))
    }

    func acceptAdvance(_ offer: LoanOffer) {
        deps.advance.accept(offer)
        sheet = nil
        store.refresh()
        store.showToast("\(Rupee.format(offer.amount)) added to \(offer.bucketName)")
    }

    func dismissAlert(_ alert: ShortfallAlert) {
        withAnimation { dismissedAlertID = alert.id }
    }
}
