import Foundation
import SwiftData

/// WalletRepository backed by SwiftData. The only place in the app that touches ModelContext.
@MainActor
final class SwiftDataWalletRepository: WalletRepository {
    private let context: ModelContext

    init(context: ModelContext) {
        self.context = context
    }

    // MARK: Profile

    func loadProfile() -> UserProfile? {
        (try? context.fetch(FetchDescriptor<ProfileEntity>()))?.first?.domain
    }

    func save(profile: UserProfile) {
        if let existing = (try? context.fetch(FetchDescriptor<ProfileEntity>()))?.first {
            existing.update(from: profile)
        } else {
            context.insert(ProfileEntity(from: profile))
        }
        persist()
    }

    // MARK: Buckets

    func loadBuckets() -> [Bucket] {
        let descriptor = FetchDescriptor<BucketEntity>(sortBy: [SortDescriptor(\.priority)])
        return ((try? context.fetch(descriptor)) ?? []).map(\.domain)
    }

    func save(buckets: [Bucket]) {
        let existing = (try? context.fetch(FetchDescriptor<BucketEntity>())) ?? []
        var byID = Dictionary(uniqueKeysWithValues: existing.map { ($0.id, $0) })
        for bucket in buckets {
            if let entity = byID.removeValue(forKey: bucket.id) {
                entity.update(from: bucket)
            } else {
                context.insert(BucketEntity(from: bucket))
            }
        }
        persist()
    }

    func deleteBucket(id: UUID) {
        let descriptor = FetchDescriptor<BucketEntity>(predicate: #Predicate { $0.id == id })
        for entity in (try? context.fetch(descriptor)) ?? [] { context.delete(entity) }
        persist()
    }

    // MARK: Transactions

    func loadTransactions(limit: Int?) -> [WalletTransaction] {
        var descriptor = FetchDescriptor<TransactionEntity>(sortBy: [SortDescriptor(\.sequence, order: .reverse)])
        if let limit { descriptor.fetchLimit = limit }
        return ((try? context.fetch(descriptor)) ?? []).map(\.domain)
    }

    func add(transactions: [WalletTransaction]) {
        guard !transactions.isEmpty else { return }
        var descriptor = FetchDescriptor<TransactionEntity>(sortBy: [SortDescriptor(\.sequence, order: .reverse)])
        descriptor.fetchLimit = 1
        var next = ((try? context.fetch(descriptor))?.first?.sequence ?? 0) + 1
        for transaction in transactions {
            context.insert(TransactionEntity(from: transaction, sequence: next))
            next += 1
        }
        persist()
    }

    // MARK: Reset

    func resetAll() {
        try? context.delete(model: ProfileEntity.self)
        try? context.delete(model: BucketEntity.self)
        try? context.delete(model: TransactionEntity.self)
        persist()
    }

    private func persist() {
        do { try context.save() } catch { assertionFailure("SwiftData save failed: \(error)") }
    }
}
