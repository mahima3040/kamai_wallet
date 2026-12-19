import Foundation

/// How a bucket pays out on its due date.
enum PayoutMethod: String, Codable, CaseIterable {
    /// A biller available on Paytm (electricity, mobile, gas): paid by autopay.
    case billAutopay
    /// A person (landlord, family): sent to a pre-registered beneficiary.
    case transfer
}

/// A bill bucket inside the wallet. Buckets are sub-ledgers of one wallet, not separate wallets.
struct Bucket: Identifiable, Equatable {
    let id: UUID
    var name: String          // e.g. "Rent"
    var detail: String        // e.g. "To Mr. Gupta"
    var icon: String          // SF Symbol
    var target: Int
    var balance: Int
    /// 1 fills first.
    var priority: Int
    var dueDay: Int
    var payout: PayoutMethod
    var payee: String
    var autopay: Bool
    /// Month index (year * 12 + month) of the last payout, so a bill is paid once a month.
    var lastPaidMonth: Int?

    var remaining: Int { max(0, target - balance) }
    var isFull: Bool { balance >= target }
    func isPaid(inMonthOf date: Date) -> Bool { lastPaidMonth == DateMath.monthIndex(of: date) }
    var progress: Double { target == 0 ? 0 : min(1, Double(balance) / Double(target)) }
}
