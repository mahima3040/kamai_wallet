import Foundation

/// Persistence boundary for the user's wallet. The Domain layer only knows this protocol.
@MainActor
protocol WalletRepository: AnyObject {
    func loadProfile() -> UserProfile?
    func save(profile: UserProfile)

    func loadBuckets() -> [Bucket]
    func save(buckets: [Bucket])
    func deleteBucket(id: UUID)

    func loadTransactions(limit: Int?) -> [WalletTransaction]
    func add(transactions: [WalletTransaction])

    func resetAll()
}

/// Past payment history. In production this comes from Paytm's transaction data (with consent);
/// in the prototype it is hardcoded.
protocol HistoryRepository {
    func history(for type: EarnerType, endingOn end: Date) -> [HistoryRecord]
}

/// The "AI" boundary. In production an LLM would label counterparties and write messages,
/// while every money calculation stays in code. The prototype uses an on-device rule engine.
protocol FinancialInsightService {
    func analyze(history: [HistoryRecord], type: EarnerType, today: Date) -> AnalysisResult
}
