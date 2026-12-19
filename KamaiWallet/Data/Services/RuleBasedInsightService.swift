import Foundation

/// On-device stand-in for the AI layer.
///
/// In production, an LLM would do the *understanding* (who is "Gupta ji"? is this rent?)
/// and the *language* (the Hinglish messages). The arithmetic below (totals, rates,
/// due dates) stays in plain code, so a model can never invent a number.
struct RuleBasedInsightService: FinancialInsightService {

    func analyze(history: [HistoryRecord], type: EarnerType, today: Date) -> AnalysisResult {
        // History covers about two months; monthly figures are the average of the two.
        let lastMonth = history
        let months = 2
        let income: Int = Self.total(lastMonth, .businessEarning) / months
        let business: Int = Self.total(lastMonth, .stock) / months
        let invested: Int = Self.total(lastMonth, .investment) / months

        // Household spending by category (SpendSense-style view).
        var household: [String: Int] = [:]
        for record in lastMonth {
            if case .household(let category) = record.kind { household[category, default: 0] += record.amount }
        }
        household = household.mapValues { $0 / months }
        let householdTotal = household.values.reduce(0, +)

        // Recurring obligations: anything paid in both months is a bucket candidate.
        var groups: [String: [HistoryRecord]] = [:]
        for record in history {
            switch record.kind {
            case .bill(let category): groups["bill|\(category)", default: []].append(record)
            case .transferOut: groups["transfer|\(record.counterparty)", default: []].append(record)
            default: break
            }
        }
        var suggestions: [BucketSuggestion] = []
        var lateNote: (name: String, days: Int)?
        for (key, records) in groups where records.count >= 2 {
            let latest = records.max { $0.date < $1.date }!
            let days = records.map { DateMath.day(of: $0.date) }
            let dueDay = days.min() ?? 1
            let lateBy = DateMath.day(of: latest.date) - dueDay
            let label = Self.label(for: key, counterparty: latest.counterparty)
            if lateBy > 0 { lateNote = (label.name, lateBy) }
            suggestions.append(BucketSuggestion(
                name: label.name, detail: label.english, icon: label.icon,
                monthlyAmount: latest.amount, dueDay: dueDay,
                payout: key.hasPrefix("bill") ? .billAutopay : .transfer,
                payee: latest.counterparty))
        }
        suggestions.sort { $0.monthlyAmount > $1.monthlyAmount }
        let bills = suggestions.reduce(0) { $0 + $1.monthlyAmount }

        let safeIncome = max(income, 1)
        let rawBillRate = Double(bills) / Double(safeIncome)
        // Round up to the next 5% as a safety buffer for slow days.
        let billRate = min(0.8, (rawBillRate * 20).rounded(.up) / 20)
        let spendRate: Double
        if type == .dailySeller {
            // Daily sellers: what the household really spends per rupee earned.
            spendRate = min(0.5, (Double(householdTotal) / Double(safeIncome) * 20).rounded() / 20)
        } else {
            // Salaried: whatever is left after bills, rounded down, becomes the month's spending budget.
            spendRate = max(0.1, (Double(income - bills) / Double(safeIncome) * 20).rounded(.down) / 20)
        }

        // Month-end crisis signal.
        let borrowed = history.filter { $0.kind == .personalIn && $0.counterparty.contains("loan") }
        var shortfall = 0
        var note = ""
        if let late = lateNote {
            shortfall = suggestions.first { $0.name == late.name }?.monthlyAmount ?? 0
            note = "Last month, \(late.name.lowercased()) was paid \(late.days) days late."
        } else if let loan = borrowed.first {
            shortfall = loan.amount
            note = "Last month, money ran out on the \(DateText.ordinal(DateMath.day(of: loan.date))) and you borrowed \(Rupee.format(loan.amount))."
        }

        let headline: String
        let english: String
        if type == .dailySeller {
            headline = "You earn every day, but bills come once a month."
            english = "Kamai will set aside a small share of each day's earnings so bills are ready on time."
        } else {
            headline = "Bills first on payday, then a daily budget."
            english = "Kamai protects your bills the moment salary arrives and paces the rest to last the month."
        }

        return AnalysisResult(
            monthlyIncome: income, monthlyBills: bills, monthlyHousehold: householdTotal,
            monthlyBusiness: business, monthlyInvested: invested, lastShortfall: shortfall,
            shortfallNote: note, suggestions: suggestions, billRate: billRate, spendRate: spendRate,
            householdCategories: household.map { CategoryTotal(name: $0.key, amount: $0.value) }
                .sorted { $0.amount > $1.amount },
            headline: headline, headlineDetail: english)
    }

    private static func total(_ records: [HistoryRecord], _ kind: HistoryRecord.Kind) -> Int {
        var sum = 0
        for record in records where record.kind == kind { sum += record.amount }
        return sum
    }

    /// Stand-in for the LLM's labelling step: turns raw counterparties into friendly bucket names.
    static func label(for key: String, counterparty: String) -> (name: String, english: String, icon: String) {
        let lower = counterparty.lowercased()
        if lower.contains("landlord") { return ("Rent", "To \(counterparty.replacingOccurrences(of: " (landlord)", with: ""))", "house.fill") }
        if lower == "mother" { return ("Money home", "To Mother", "heart.fill") }
        if key.contains("Electricity") { return ("Electricity", "Electricity board", "bolt.fill") }
        if key.contains("Gas") { return ("Cooking gas", "LPG cylinder", "flame.fill") }
        if key.contains("Mobile") { return ("Mobile", "Phone recharge", "iphone") }
        if key.contains("School") { return ("School fees", "Children's school", "graduationcap.fill") }
        return (counterparty, counterparty, "tray.fill")
    }
}
