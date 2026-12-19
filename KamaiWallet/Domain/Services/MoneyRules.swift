import Foundation

/// The core money rules. Pure functions, fully unit-tested.
enum SplitCalculator {

    /// Daily earner: a personalised share of the day's earnings fills bill buckets in priority
    /// order, a share goes to Ready to spend (up to the wallet cap), the rest stays in the bank.
    static func daily(earnings: Int, profile: UserProfile, buckets: [Bucket]) -> SplitPlan {
        guard earnings > 0 else { return .empty }
        var billShare = Int((Double(earnings) * profile.billRate).rounded())
        var allocations: [BucketAllocation] = []
        for bucket in buckets.sorted(by: { $0.priority < $1.priority }) where billShare > 0 {
            let put = min(bucket.remaining, billShare)
            guard put > 0 else { continue }
            allocations.append(BucketAllocation(bucketID: bucket.id, name: bucket.name, icon: bucket.icon, amount: put))
            billShare -= put
        }
        let bucketTotal = allocations.reduce(0) { $0 + $1.amount }
        let spendRoom = max(0, profile.walletSpendCap - profile.spendBalance)
        let wantedSpend = Int((Double(earnings) * profile.spendRate).rounded())
        let toSpend = min(wantedSpend, spendRoom, earnings - bucketTotal)
        return SplitPlan(total: earnings, allocations: allocations, toSpend: toSpend,
                         staysInBank: earnings - bucketTotal - toSpend)
    }

    /// Salaried user: on payday, fill every bucket for the month, move the month's spending
    /// budget to the wallet, keep the rest in the bank.
    static func payday(salary: Int, profile: UserProfile, buckets: [Bucket]) -> SplitPlan {
        guard salary > 0 else { return .empty }
        var left = salary
        var allocations: [BucketAllocation] = []
        for bucket in buckets.sorted(by: { $0.priority < $1.priority }) where left > 0 {
            let put = min(bucket.remaining, left)
            guard put > 0 else { continue }
            allocations.append(BucketAllocation(bucketID: bucket.id, name: bucket.name, icon: bucket.icon, amount: put))
            left -= put
        }
        let spendRoom = max(0, profile.walletSpendCap - profile.spendBalance)
        let wantedSpend = Int((Double(salary) * profile.spendRate).rounded())
        let toSpend = min(wantedSpend, spendRoom, left)
        return SplitPlan(total: salary, allocations: allocations, toSpend: toSpend, staysInBank: left - toSpend)
    }
}

/// Forecasts whether bill buckets will fill before their due dates at the current earning pace.
enum ShortfallForecaster {
    static func check(profile: UserProfile, buckets: [Bucket]) -> ShortfallAlert? {
        if profile.earnerType == .monthlySalary { return salaried(profile: profile) }
        let dailyBillInflow = Double(profile.expectedDailyEarning) * profile.billRate
        let pendingBillShare = Int(Double(profile.todayEarnings) * profile.billRate)
        var cumulativeNeed = -pendingBillShare
        for bucket in buckets.sorted(by: { $0.priority < $1.priority }) {
            cumulativeNeed += bucket.remaining
            guard bucket.remaining > 0 else { continue }
            let days = DateMath.daysUntil(dueDay: bucket.dueDay, from: profile.simulatedDate)
            let projected = Int(dailyBillInflow * Double(days))
            let gap = cumulativeNeed - projected
            if gap > 0 {
                let rounded = Int((Double(gap) / 100).rounded(.up)) * 100
                return ShortfallAlert(bucketID: bucket.id, bucketName: bucket.name, shortfall: rounded,
                                      daysLeft: days,
                                      dueDate: DateMath.nextDueDate(dueDay: bucket.dueDay, from: profile.simulatedDate))
            }
        }
        return nil
    }

    /// Salaried: will Ready to spend last until payday at a basic daily need?
    static func salaried(profile: UserProfile) -> ShortfallAlert? {
        // Nothing to forecast on payday itself, before the salary plan is applied.
        guard profile.walletSpendCap > 0, DateMath.day(of: profile.simulatedDate) != 1 else { return nil }
        let days = DateMath.daysUntilPayday(from: profile.simulatedDate)
        let basicDaily = Double(profile.walletSpendCap) / 30 * 0.6   // essentials only
        let need = Int(basicDaily * Double(days))
        let gap = need - profile.spendBalance
        guard gap >= 300, days >= 3 else { return nil }
        let rounded = Int((Double(gap) / 100).rounded(.up)) * 100
        return ShortfallAlert(bucketID: nil, bucketName: "Monthly spending", shortfall: rounded,
                              daysLeft: days, dueDate: DateMath.adding(days: days, to: profile.simulatedDate))
    }
}

/// Pays buckets that are due on a date. Money comes from the bucket first, then the bank.
enum BillScheduler {
    static func payDue(on date: Date, profile: inout UserProfile, buckets: inout [Bucket]) -> [BillPayment] {
        var payments: [BillPayment] = []
        let month = DateMath.monthIndex(of: date)
        for index in buckets.indices {
            let bucket = buckets[index]
            guard DateMath.isDue(dueDay: bucket.dueDay, on: date), bucket.lastPaidMonth != month else { continue }
            let fromBucket = min(bucket.balance, bucket.target)
            let fromBank = min(bucket.target - fromBucket, max(0, profile.bankBalance))
            buckets[index].balance -= fromBucket
            buckets[index].lastPaidMonth = month
            profile.bankBalance -= fromBank
            payments.append(BillPayment(bucketName: bucket.name, payee: bucket.payee,
                                        amount: fromBucket + fromBank, fromBucket: fromBucket, fromBank: fromBank))
        }
        return payments
    }
}

/// Applies a split plan: bank -> wallet buckets and Ready to spend.
enum MoneyMover {
    static func apply(_ plan: SplitPlan, profile: inout UserProfile, buckets: inout [Bucket]) {
        profile.bankBalance -= plan.movedToWallet
        profile.spendBalance += plan.toSpend
        for allocation in plan.allocations {
            if let i = buckets.firstIndex(where: { $0.id == allocation.bucketID }) {
                buckets[i].balance += allocation.amount
            }
        }
    }
}
