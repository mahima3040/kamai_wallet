import Foundation

/// Reads the user's past history and asks the insight service what it means.
struct AnalyzeHistoryUseCase {
    let history: HistoryRepository
    let insights: FinancialInsightService

    func execute(type: EarnerType, today: Date) -> AnalysisResult {
        insights.analyze(history: history.history(for: type, endingOn: today), type: type, today: today)
    }
}

/// Saves the confirmed buckets and the starting state of the three money places.
@MainActor
struct CompleteSetupUseCase {
    let repository: WalletRepository

    func execute(name: String, type: EarnerType, analysis: AnalysisResult,
                 suggestions: [BucketSuggestion], billRate: Double, startDate: Date) {
        repository.resetAll()

        // Fill order follows the next due date, so the bill that comes first is funded first.
        let chosen = suggestions.filter(\.selected)
            .sorted { DateMath.daysUntil(dueDay: $0.dueDay, from: startDate) < DateMath.daysUntil(dueDay: $1.dueDay, from: startDate) }
        let buckets = chosen.enumerated().map { index, s in
            Bucket(id: UUID(), name: s.name, detail: s.detail, icon: s.icon,
                   target: s.monthlyAmount, balance: 0, priority: index + 1, dueDay: s.dueDay,
                   payout: s.payout, payee: s.payee, autopay: true, lastPaidMonth: nil)
        }

        let isSeller = type == .dailySeller
        let expectedDaily = max(1, analysis.monthlyIncome / 30)
        let spendCap = isSeller
            ? Int(Double(expectedDaily) * analysis.spendRate * 7)        // about a week of spending
            : Int(Double(analysis.monthlyIncome) * analysis.spendRate)   // the month's budget

        let profile = UserProfile(
            name: name, earnerType: type, consentGiven: true, setupComplete: true,
            billRate: billRate, spendRate: analysis.spendRate, walletSpendCap: spendCap,
            bankBalance: isSeller ? 6_000 : 2_500, spendBalance: 0, savingsBalance: 0,
            todayEarnings: 0, expectedDailyEarning: expectedDaily,
            monthlySalary: isSeller ? 0 : analysis.monthlyIncome,
            loanOutstanding: 0, simulatedDate: startDate, knownPersonalSenders: [])
        repository.save(profile: profile)
        repository.save(buckets: buckets)
        repository.add(transactions: [
            WalletTransaction(date: startDate, title: "Kamai turned on",
                              subtitle: "\(buckets.count) bill buckets created",
                              amount: 0, kind: .walletLoad, place: .wallet, isCredit: true)
        ])
    }
}
