import Foundation

struct BucketAllocation: Identifiable, Equatable {
    var id: UUID { bucketID }
    let bucketID: UUID
    let name: String
    let icon: String
    let amount: Int
}

/// How an amount of earnings is divided between the three places.
struct SplitPlan: Equatable {
    var total: Int
    var allocations: [BucketAllocation]
    var toSpend: Int
    var staysInBank: Int

    var bucketTotal: Int { allocations.reduce(0) { $0 + $1.amount } }
    var movedToWallet: Int { bucketTotal + toSpend }

    static let empty = SplitPlan(total: 0, allocations: [], toSpend: 0, staysInBank: 0)
}

struct BillPayment: Identifiable, Equatable {
    let id = UUID()
    let bucketName: String
    let payee: String
    let amount: Int
    let fromBucket: Int
    let fromBank: Int
}

struct CloseDayResult: Equatable {
    var plan: SplitPlan
    var paidBills: [BillPayment]
    var loanRepaid: Int
    var newDate: Date
}

struct ShortfallAlert: Identifiable, Equatable {
    var id: String { bucketID?.uuidString ?? "spend" }
    /// nil = the shortfall is in Ready to spend (salaried user before payday).
    let bucketID: UUID?
    let bucketName: String
    let shortfall: Int
    let daysLeft: Int
    let dueDate: Date
}

struct LoanOffer: Equatable {
    let amount: Int
    let fee: Int
    let dailyRepayment: Int
    let lender: String
    let bucketID: UUID?
    let bucketName: String
    let coolingOffDays: Int
    var totalRepayable: Int { amount + fee }
}

struct SavingsProduct: Identifiable, Equatable {
    let id: String
    let name: String
    let detail: String
    let icon: String
}

struct SavingsSuggestion: Equatable {
    let amount: Int
    let products: [SavingsProduct]
}

/// Money that arrived from a person the app doesn't know yet.
struct PendingIncoming: Identifiable, Equatable {
    let id = UUID()
    let amount: Int
    let sender: String
}

enum IncomingSource: Equatable {
    case businessQR(customer: String)
    case employer(name: String)
    case person(name: String)
}

enum IncomingOutcome: Equatable {
    case earning
    case personal
    case needsConfirmation(PendingIncoming)
    case payday(SplitPlan)
}

enum PaySource: Equatable {
    case wallet
    case bank
    case bucket(UUID)
}

struct Merchant: Identifiable, Equatable {
    let id: String
    let name: String
    let category: String
    let icon: String
}
