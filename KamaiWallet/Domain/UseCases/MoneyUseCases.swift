import Foundation

enum WalletError: Error, Equatable {
    case notSetUp
    case insufficientFunds
}

/// Money arriving in the bank account. Only earnings are ever split into buckets.
@MainActor
struct RecordIncomingUseCase {
    let repository: WalletRepository

    func execute(amount: Int, source: IncomingSource) -> IncomingOutcome {
        guard var profile = repository.loadProfile() else { return .personal }
        switch source {
        case .businessQR(let customer):
            profile.bankBalance += amount
            profile.todayEarnings += amount
            repository.save(profile: profile)
            repository.add(transactions: [
                WalletTransaction(date: profile.simulatedDate, title: "QR payment from \(customer)",
                                  subtitle: "Business QR → Bank", amount: amount,
                                  kind: .earning, place: .bank, isCredit: true)
            ])
            return .earning

        case .employer(let name):
            profile.bankBalance += amount
            repository.save(profile: profile)
            repository.add(transactions: [
                WalletTransaction(date: profile.simulatedDate, title: "Salary from \(name)",
                                  subtitle: "Credited to bank", amount: amount,
                                  kind: .earning, place: .bank, isCredit: true)
            ])
            let plan = SplitCalculator.payday(salary: amount, profile: profile, buckets: repository.loadBuckets())
            return .payday(plan)

        case .person(let name):
            if profile.knownPersonalSenders.contains(name) {
                return recordPersonal(amount: amount, sender: name, profile: &profile)
            }
            return .needsConfirmation(PendingIncoming(amount: amount, sender: name))
        }
    }

    /// The user answered "Is this money you earned?".
    func confirm(_ pending: PendingIncoming, isEarning: Bool, remember: Bool) {
        guard var profile = repository.loadProfile() else { return }
        if isEarning {
            _ = execute(amount: pending.amount, source: .businessQR(customer: pending.sender))
            return
        }
        if remember, !profile.knownPersonalSenders.contains(pending.sender) {
            profile.knownPersonalSenders.append(pending.sender)
        }
        _ = recordPersonal(amount: pending.amount, sender: pending.sender, profile: &profile)
    }

    private func recordPersonal(amount: Int, sender: String, profile: inout UserProfile) -> IncomingOutcome {
        profile.bankBalance += amount
        repository.save(profile: profile)
        repository.add(transactions: [
            WalletTransaction(date: profile.simulatedDate, title: "Received from \(sender)",
                              subtitle: "Personal money · not split", amount: amount,
                              kind: .personalIn, place: .bank, isCredit: true)
        ])
        return .personal
    }
}

/// "Close the day": moves today's share of earnings to the wallet, repays any advance,
/// moves to the next day and pays bills that fall due.
@MainActor
struct CloseDayUseCase {
    let repository: WalletRepository

    func preview() -> SplitPlan {
        guard let profile = repository.loadProfile() else { return .empty }
        return SplitCalculator.daily(earnings: profile.todayEarnings, profile: profile, buckets: repository.loadBuckets())
    }

    func execute() -> CloseDayResult? {
        guard var profile = repository.loadProfile() else { return nil }
        var buckets = repository.loadBuckets()
        var records: [WalletTransaction] = []
        let today = profile.simulatedDate

        let plan = SplitCalculator.daily(earnings: profile.todayEarnings, profile: profile, buckets: buckets)
        if plan.movedToWallet > 0 {
            MoneyMover.apply(plan, profile: &profile, buckets: &buckets)
            records.append(WalletTransaction(date: today, title: "Day closed · Bank → Wallet",
                                             subtitle: "\(Rupee.format(plan.bucketTotal)) to bills · \(Rupee.format(plan.toSpend)) to spend",
                                             amount: plan.movedToWallet, kind: .walletLoad, place: .wallet, isCredit: true))
        }

        // Earning pace for the forecast (7-day moving average).
        profile.expectedDailyEarning = Int((Double(profile.expectedDailyEarning) * 6 + Double(profile.todayEarnings)) / 7)
        profile.todayEarnings = 0

        // Kamai Advance repayment: small daily amount from the bank account.
        var repaid = 0
        if profile.loanOutstanding > 0 {
            repaid = min(100, profile.loanOutstanding, max(0, profile.bankBalance))
            profile.loanOutstanding -= repaid
            profile.bankBalance -= repaid
            if repaid > 0 {
                records.append(WalletTransaction(date: today, title: "Kamai Advance repayment",
                                                 subtitle: "Paid from bank", amount: repaid,
                                                 kind: .loanRepay, place: .bank, isCredit: false))
            }
        }

        // Next day: pay what falls due.
        let newDate = DateMath.adding(days: 1, to: today)
        profile.simulatedDate = newDate
        let paid = BillScheduler.payDue(on: newDate, profile: &profile, buckets: &buckets)
        for bill in paid {
            records.append(WalletTransaction(date: newDate, title: "\(bill.bucketName) paid to \(bill.payee)",
                                             subtitle: bill.fromBank > 0 ? "Bucket \(Rupee.format(bill.fromBucket)) + bank \(Rupee.format(bill.fromBank))" : "Autopay from bucket",
                                             amount: bill.amount, kind: .billPaid, place: .wallet, isCredit: false))
        }

        repository.save(profile: profile)
        repository.save(buckets: buckets)
        repository.add(transactions: records)
        return CloseDayResult(plan: plan, paidBills: paid, loanRepaid: repaid, newDate: newDate)
    }
}

/// Salaried users: apply the payday plan after the salary arrives.
@MainActor
struct ApplyPaydayUseCase {
    let repository: WalletRepository

    func execute(_ plan: SplitPlan) {
        guard var profile = repository.loadProfile() else { return }
        var buckets = repository.loadBuckets()
        let guarded = plan.movedToWallet <= profile.bankBalance ? plan
            : SplitCalculator.payday(salary: profile.bankBalance, profile: profile, buckets: buckets)
        MoneyMover.apply(guarded, profile: &profile, buckets: &buckets)
        repository.save(profile: profile)
        repository.save(buckets: buckets)
        repository.add(transactions: [
            WalletTransaction(date: profile.simulatedDate, title: "Payday plan · Bank → Wallet",
                              subtitle: "\(Rupee.format(guarded.bucketTotal)) to bills · \(Rupee.format(guarded.toSpend)) for the month",
                              amount: guarded.movedToWallet, kind: .walletLoad, place: .wallet, isCredit: true)
        ])
    }
}

/// Paying a merchant by QR. Ready to spend first; the bank or an unlocked bucket only if chosen.
@MainActor
struct PayMerchantUseCase {
    let repository: WalletRepository

    func execute(merchant: Merchant, amount: Int, source: PaySource) throws {
        guard var profile = repository.loadProfile() else { throw WalletError.notSetUp }
        var buckets = repository.loadBuckets()
        var subtitle = ""
        var place = MoneyPlace.wallet
        switch source {
        case .wallet:
            guard profile.spendBalance >= amount else { throw WalletError.insufficientFunds }
            profile.spendBalance -= amount
            subtitle = "From Ready to spend"
        case .bank:
            guard profile.bankBalance >= amount else { throw WalletError.insufficientFunds }
            profile.bankBalance -= amount
            subtitle = "UPI from bank"
            place = .bank
        case .bucket(let id):
            guard let i = buckets.firstIndex(where: { $0.id == id }) else { throw WalletError.insufficientFunds }
            let fromSpend = min(profile.spendBalance, amount)
            let fromBucket = amount - fromSpend
            guard buckets[i].balance >= fromBucket else { throw WalletError.insufficientFunds }
            profile.spendBalance -= fromSpend
            buckets[i].balance -= fromBucket
            subtitle = "Unlocked \(Rupee.format(fromBucket)) from \(buckets[i].name)"
        }
        repository.save(profile: profile)
        repository.save(buckets: buckets)
        repository.add(transactions: [
            WalletTransaction(date: profile.simulatedDate, title: merchant.name, subtitle: subtitle,
                              amount: amount, kind: .spend, place: place, isCredit: false, category: merchant.category)
        ])
    }
}

/// Bucket management: release money back to the bank, toggle autopay, reorder, edit.
@MainActor
struct ManageBucketsUseCase {
    let repository: WalletRepository

    func release(bucketID: UUID) {
        guard var profile = repository.loadProfile() else { return }
        var buckets = repository.loadBuckets()
        guard let i = buckets.firstIndex(where: { $0.id == bucketID }), buckets[i].balance > 0 else { return }
        let amount = buckets[i].balance
        buckets[i].balance = 0
        profile.bankBalance += amount
        repository.save(profile: profile)
        repository.save(buckets: buckets)
        repository.add(transactions: [
            WalletTransaction(date: profile.simulatedDate, title: "\(buckets[i].name) → Bank",
                              subtitle: "Moved back to bank", amount: amount,
                              kind: .bucketToBank, place: .bank, isCredit: true)
        ])
    }

    func update(_ bucket: Bucket) {
        var buckets = repository.loadBuckets()
        if let i = buckets.firstIndex(where: { $0.id == bucket.id }) { buckets[i] = bucket }
        repository.save(buckets: buckets)
    }

    func reorder(ids: [UUID]) {
        var buckets = repository.loadBuckets()
        for (index, id) in ids.enumerated() {
            if let i = buckets.firstIndex(where: { $0.id == id }) { buckets[i].priority = index + 1 }
        }
        repository.save(buckets: buckets)
    }

    func add(name: String, detail: String, icon: String, target: Int, dueDay: Int) {
        var buckets = repository.loadBuckets()
        let bucket = Bucket(id: UUID(), name: name, detail: detail, icon: icon, target: target,
                            balance: 0, priority: buckets.count + 1, dueDay: dueDay, payout: .billAutopay,
                            payee: name, autopay: true, lastPaidMonth: nil)
        buckets.append(bucket)
        repository.save(buckets: buckets)
    }
}
