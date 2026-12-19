import Foundation
import SwiftData

// SwiftData persistence models. They stay inside the Data layer; the app works with
// plain Domain structs and mappers convert between the two.

@Model
final class ProfileEntity {
    var name: String
    var earnerTypeRaw: String
    var consentGiven: Bool
    var setupComplete: Bool
    var billRate: Double
    var spendRate: Double
    var walletSpendCap: Int
    var bankBalance: Int
    var spendBalance: Int
    var savingsBalance: Int
    var todayEarnings: Int
    var expectedDailyEarning: Int
    var monthlySalary: Int
    var loanOutstanding: Int
    var simulatedDate: Date
    var knownPersonalSenders: [String]

    init(from p: UserProfile) {
        name = p.name
        earnerTypeRaw = p.earnerType.rawValue
        consentGiven = p.consentGiven
        setupComplete = p.setupComplete
        billRate = p.billRate
        spendRate = p.spendRate
        walletSpendCap = p.walletSpendCap
        bankBalance = p.bankBalance
        spendBalance = p.spendBalance
        savingsBalance = p.savingsBalance
        todayEarnings = p.todayEarnings
        expectedDailyEarning = p.expectedDailyEarning
        monthlySalary = p.monthlySalary
        loanOutstanding = p.loanOutstanding
        simulatedDate = p.simulatedDate
        knownPersonalSenders = p.knownPersonalSenders
    }

    func update(from p: UserProfile) {
        name = p.name
        earnerTypeRaw = p.earnerType.rawValue
        consentGiven = p.consentGiven
        setupComplete = p.setupComplete
        billRate = p.billRate
        spendRate = p.spendRate
        walletSpendCap = p.walletSpendCap
        bankBalance = p.bankBalance
        spendBalance = p.spendBalance
        savingsBalance = p.savingsBalance
        todayEarnings = p.todayEarnings
        expectedDailyEarning = p.expectedDailyEarning
        monthlySalary = p.monthlySalary
        loanOutstanding = p.loanOutstanding
        simulatedDate = p.simulatedDate
        knownPersonalSenders = p.knownPersonalSenders
    }

    var domain: UserProfile {
        UserProfile(name: name, earnerType: EarnerType(rawValue: earnerTypeRaw) ?? .dailySeller,
                    consentGiven: consentGiven, setupComplete: setupComplete, billRate: billRate,
                    spendRate: spendRate, walletSpendCap: walletSpendCap, bankBalance: bankBalance,
                    spendBalance: spendBalance, savingsBalance: savingsBalance, todayEarnings: todayEarnings,
                    expectedDailyEarning: expectedDailyEarning, monthlySalary: monthlySalary,
                    loanOutstanding: loanOutstanding, simulatedDate: simulatedDate,
                    knownPersonalSenders: knownPersonalSenders)
    }
}

@Model
final class BucketEntity {
    @Attribute(.unique) var id: UUID
    var name: String
    var detail: String
    var icon: String
    var target: Int
    var balance: Int
    var priority: Int
    var dueDay: Int
    var payoutRaw: String
    var payee: String
    var autopay: Bool
    var lastPaidMonth: Int?

    init(from b: Bucket) {
        id = b.id
        name = b.name
        detail = b.detail
        icon = b.icon
        target = b.target
        balance = b.balance
        priority = b.priority
        dueDay = b.dueDay
        payoutRaw = b.payout.rawValue
        payee = b.payee
        autopay = b.autopay
        lastPaidMonth = b.lastPaidMonth
    }

    func update(from b: Bucket) {
        name = b.name
        detail = b.detail
        icon = b.icon
        target = b.target
        balance = b.balance
        priority = b.priority
        dueDay = b.dueDay
        payoutRaw = b.payout.rawValue
        payee = b.payee
        autopay = b.autopay
        lastPaidMonth = b.lastPaidMonth
    }

    var domain: Bucket {
        Bucket(id: id, name: name, detail: detail, icon: icon, target: target, balance: balance,
               priority: priority, dueDay: dueDay, payout: PayoutMethod(rawValue: payoutRaw) ?? .billAutopay,
               payee: payee, autopay: autopay, lastPaidMonth: lastPaidMonth)
    }
}

@Model
final class TransactionEntity {
    @Attribute(.unique) var id: UUID
    var date: Date
    /// Insertion order, so transactions on the same simulated day keep their order.
    var sequence: Int
    var title: String
    var subtitle: String
    var amount: Int
    var kindRaw: String
    var placeRaw: String
    var isCredit: Bool
    var category: String?

    init(from t: WalletTransaction, sequence: Int) {
        id = t.id
        date = t.date
        self.sequence = sequence
        title = t.title
        subtitle = t.subtitle
        amount = t.amount
        kindRaw = t.kind.rawValue
        placeRaw = t.place.rawValue
        isCredit = t.isCredit
        category = t.category
    }

    var domain: WalletTransaction {
        WalletTransaction(id: id, date: date, title: title, subtitle: subtitle, amount: amount,
                          kind: TransactionKind(rawValue: kindRaw) ?? .spend,
                          place: MoneyPlace(rawValue: placeRaw) ?? .wallet,
                          isCredit: isCredit, category: category)
    }
}

enum PersistenceSchema {
    static let models: [any PersistentModel.Type] = [ProfileEntity.self, BucketEntity.self, TransactionEntity.self]

    static func makeContainer(inMemory: Bool = false) -> ModelContainer {
        let config = ModelConfiguration(isStoredInMemoryOnly: inMemory)
        if let container = try? ModelContainer(for: Schema(models), configurations: config) {
            return container
        }
        // Prototype only: if an older build's store can't be migrated, start fresh.
        let url = config.url
        for suffix in ["", "-shm", "-wal"] {
            try? FileManager.default.removeItem(at: URL(fileURLWithPath: url.path + suffix))
        }
        do {
            return try ModelContainer(for: Schema(models), configurations: config)
        } catch {
            fatalError("Could not create the SwiftData container: \(error)")
        }
    }
}
