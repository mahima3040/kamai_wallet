import Foundation

/// Hardcoded, deterministic two-month payment history for the two personas.
/// In production this would come from the user's Paytm transactions, read with consent.
struct MockHistoryRepository: HistoryRepository {

    func history(for type: EarnerType, endingOn end: Date) -> [HistoryRecord] {
        switch type {
        case .dailySeller: return seller(endingOn: end)
        case .monthlySalary: return salaried(endingOn: end)
        }
    }

    // MARK: Ramesh: tea and snacks stall, paid all day on a business QR

    private func seller(endingOn end: Date) -> [HistoryRecord] {
        var records: [HistoryRecord] = []
        let chunks = [40, 60, 20, 120, 80, 30, 150, 50, 90, 200, 70, 25, 110, 60, 45]
        let dayTotals = [1_450, 1_700, 1_550, 1_900, 1_300, 1_650, 1_600, 1_800, 1_400, 1_650]
        for offset in 1...60 {
            let date = DateMath.adding(days: -offset, to: end)
            let day = DateMath.day(of: date)

            // Many small QR payments a day.
            var left = dayTotals[offset % dayTotals.count]
            var i = offset
            while left > 0 {
                let chunk = min(left, chunks[i % chunks.count])
                records.append(.init(date: date, amount: chunk, kind: .businessEarning, counterparty: "QR customer"))
                left -= chunk
                i += 1
            }

            // Stock bought from the wholesaler every 3 days.
            if offset % 3 == 0 {
                records.append(.init(date: date, amount: 1_200, kind: .stock, counterparty: "Wholesale Mart"))
            }
            // Daily household spending.
            records.append(.init(date: date, amount: 260, kind: .household(category: "Groceries"), counterparty: "Grocery store"))
            records.append(.init(date: date, amount: 120, kind: .household(category: "Milk & vegetables"), counterparty: "Vegetable vendor"))
            if offset % 4 == 0 {
                records.append(.init(date: date, amount: 600, kind: .household(category: "Children"), counterparty: "School stationery"))
            }
            if offset % 10 == 0 {
                records.append(.init(date: date, amount: 400, kind: .household(category: "Medicine"), counterparty: "Medical store"))
            }
            // Family occasionally sends money. Not earnings.
            if offset == 23 {
                records.append(.init(date: date, amount: 2_000, kind: .personalIn, counterparty: "Sister"))
            }

            // Monthly obligations. Last month's rent went 3 days late (8th instead of 5th).
            let lastMonth = offset <= 31
            if (day == 5 && !lastMonth) || (day == 8 && lastMonth) {
                records.append(.init(date: date, amount: 7_000, kind: .transferOut, counterparty: "Mr. Gupta (landlord)"))
            }
            if day == 10 { records.append(.init(date: date, amount: 4_000, kind: .transferOut, counterparty: "Mother")) }
            if day == 12 { records.append(.init(date: date, amount: 950, kind: .bill(category: "LPG Gas"), counterparty: "Gas agency")) }
            if day == 15 { records.append(.init(date: date, amount: 1_200, kind: .bill(category: "Electricity"), counterparty: "Electricity board")) }
            if day == 17 { records.append(.init(date: date, amount: 350, kind: .bill(category: "Mobile"), counterparty: "Mobile recharge")) }
        }
        return records
    }

    // MARK: Sunita: housekeeping staff, paid once a month

    private func salaried(endingOn end: Date) -> [HistoryRecord] {
        var records: [HistoryRecord] = []
        // Exactly the two previous calendar months, so two paydays are always included.
        let windowStart = DateMath.calendar.date(byAdding: .month, value: -2, to: end) ?? end
        for offset in 1...62 {
            let date = DateMath.adding(days: -offset, to: end)
            guard date >= windowStart else { continue }
            let day = DateMath.day(of: date)
            if day == 1 {
                records.append(.init(date: date, amount: 16_000, kind: .businessEarning, counterparty: "Green Heights Society"))
            }
            if day == 5 { records.append(.init(date: date, amount: 5_000, kind: .transferOut, counterparty: "Mr. Sharma (landlord)")) }
            if day == 7 { records.append(.init(date: date, amount: 2_500, kind: .transferOut, counterparty: "Mother")) }
            if day == 10 { records.append(.init(date: date, amount: 1_500, kind: .bill(category: "School fees"), counterparty: "School")) }
            if day == 15 { records.append(.init(date: date, amount: 600, kind: .bill(category: "Electricity"), counterparty: "Electricity board")) }
            if day == 20 { records.append(.init(date: date, amount: 299, kind: .bill(category: "Mobile"), counterparty: "Mobile recharge")) }

            // Spending is heavy early in the month, then money runs out around the 22nd.
            if day <= 21 {
                records.append(.init(date: date, amount: day <= 8 ? 380 : 220, kind: .household(category: "Groceries"), counterparty: "Grocery store"))
                records.append(.init(date: date, amount: 90, kind: .household(category: "Milk & vegetables"), counterparty: "Vegetable vendor"))
            }
            if day == 3 { records.append(.init(date: date, amount: 1_200, kind: .household(category: "Clothes"), counterparty: "Market")) }
            if day == 22 {
                records.append(.init(date: date, amount: 2_000, kind: .personalIn, counterparty: "Neighbour (loan)"))
            }
        }
        return records
    }
}
