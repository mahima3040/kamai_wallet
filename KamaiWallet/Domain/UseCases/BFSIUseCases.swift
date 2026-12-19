import Foundation

/// Kamai Advance: a small loan offered only when a bill bucket is forecast to fall short.
/// Per RBI digital lending rules the money is paid into the user's BANK account and repaid
/// from it; the app then moves it into the bucket.
@MainActor
struct KamaiAdvanceUseCase {
    let repository: WalletRepository

    func offer(for alert: ShortfallAlert) -> LoanOffer {
        let fee = max(10, Int((Double(alert.shortfall) * 0.015).rounded()))  // illustrative
        return LoanOffer(amount: alert.shortfall, fee: fee, dailyRepayment: 100,
                         lender: "Partner NBFC (demo)", bucketID: alert.bucketID,
                         bucketName: alert.bucketName, coolingOffDays: 1)
    }

    func accept(_ offer: LoanOffer) {
        guard var profile = repository.loadProfile() else { return }
        var buckets = repository.loadBuckets()
        profile.bankBalance += offer.amount
        profile.loanOutstanding += offer.totalRepayable
        var records = [
            WalletTransaction(date: profile.simulatedDate, title: "Kamai Advance from \(offer.lender)",
                              subtitle: "Disbursed to bank account", amount: offer.amount,
                              kind: .loanIn, place: .bank, isCredit: true)
        ]
        if offer.bucketID == nil {
            let move = min(offer.amount, profile.bankBalance)
            profile.bankBalance -= move
            profile.spendBalance += move
            records.append(WalletTransaction(date: profile.simulatedDate, title: "Bank → Ready to spend",
                                             subtitle: "Advance moved to wallet", amount: move,
                                             kind: .walletLoad, place: .wallet, isCredit: true))
        } else if let i = buckets.firstIndex(where: { $0.id == offer.bucketID }) {
            let move = min(offer.amount, buckets[i].remaining)
            buckets[i].balance += move
            profile.bankBalance -= move
            records.append(WalletTransaction(date: profile.simulatedDate, title: "Bank → \(buckets[i].name) bucket",
                                             subtitle: "Advance moved to bucket", amount: move,
                                             kind: .walletLoad, place: .wallet, isCredit: true))
        }
        repository.save(profile: profile)
        repository.save(buckets: buckets)
        repository.add(transactions: records)
    }
}

/// Suggests investing money in the bank beyond what the business needs.
/// The wallet pays no interest, so savings always leave the wallet.
@MainActor
struct SavingsUseCase {
    let repository: WalletRepository

    static let products = [
        SavingsProduct(id: "fd", name: "Fixed Deposit", detail: "Partner bank · fixed return", icon: "building.columns.fill"),
        SavingsProduct(id: "liquid", name: "Liquid Fund", detail: "Paytm Money · withdraw any time", icon: "chart.line.uptrend.xyaxis"),
        SavingsProduct(id: "gold", name: "Digital Gold", detail: "Start from ₹10", icon: "circle.hexagongrid.fill"),
    ]

    func businessBuffer(for type: EarnerType) -> Int { type == .dailySeller ? 5_000 : 3_000 }

    func suggestion() -> SavingsSuggestion? {
        guard let profile = repository.loadProfile() else { return nil }
        let surplus = profile.bankBalance - profile.todayEarnings - businessBuffer(for: profile.earnerType)
        guard surplus >= 1_000 else { return nil }
        return SavingsSuggestion(amount: (surplus / 500) * 500, products: Self.products)
    }

    func invest(amount: Int, product: SavingsProduct) {
        guard var profile = repository.loadProfile(), profile.bankBalance >= amount else { return }
        profile.bankBalance -= amount
        profile.savingsBalance += amount
        repository.save(profile: profile)
        repository.add(transactions: [
            WalletTransaction(date: profile.simulatedDate, title: "Invested in \(product.name)",
                              subtitle: "Bank → Savings", amount: amount, kind: .invest, place: .savings, isCredit: false)
        ])
    }
}

/// Prototype-only helpers that drive the simulated calendar for the demo.
@MainActor
struct DemoScenarioUseCase {
    let repository: WalletRepository
    let incoming: RecordIncomingUseCase
    let closeDay: CloseDayUseCase

    private let customers = ["Customer", "Mr. Sharma", "Neha", "Rakesh", "Arjun", "Mrs. Iyer", "Ravi"]

    /// A full day of small QR payments that add up to roughly `total`.
    func simulateSalesDay(total: Int) {
        var left = total
        var i = 0
        while left > 0 {
            let chunk = min(left, [80, 120, 150, 200, 60, 240, 90, 180][i % 8])
            _ = incoming.execute(amount: chunk, source: .businessQR(customer: customers[i % customers.count]))
            left -= chunk
            i += 1
        }
    }

    /// Several slow days in a row (e.g. rain): low sales, then close each day.
    func simulateSlowDays(_ days: Int) {
        for _ in 0..<days {
            simulateSalesDay(total: 300)
            _ = closeDay.execute()
        }
    }

    /// Normal days: sales and close, to fast-forward the month.
    func simulateNormalDays(_ days: Int) {
        for d in 0..<days {
            simulateSalesDay(total: 1_400 + (d % 3) * 150)
            _ = closeDay.execute()
        }
    }
}
