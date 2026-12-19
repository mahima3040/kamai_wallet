import Foundation

/// One entry of past payment history, used only for analysis.
struct HistoryRecord: Equatable {
    enum Kind: Equatable {
        case businessEarning          // merchant QR settlement or salary
        case personalIn               // money from family or friends
        case bill(category: String)   // a biller paid on Paytm
        case transferOut              // rent / money home sent by UPI
        case stock                    // business purchases
        case household(category: String)
        case investment
    }

    var date: Date
    var amount: Int
    var kind: Kind
    var counterparty: String
}

/// A bucket the analysis suggests, before the user confirms it.
struct BucketSuggestion: Identifiable, Equatable {
    let id = UUID()
    var name: String
    var detail: String
    var icon: String
    var monthlyAmount: Int
    var dueDay: Int
    var payout: PayoutMethod
    var payee: String
    var selected: Bool = true

    static func == (lhs: BucketSuggestion, rhs: BucketSuggestion) -> Bool { lhs.id == rhs.id && lhs.selected == rhs.selected && lhs.monthlyAmount == rhs.monthlyAmount }
}

struct CategoryTotal: Identifiable, Equatable {
    var id: String { name }
    var name: String
    var amount: Int
}

/// What the assistant learned from the user's history.
struct AnalysisResult: Equatable {
    var monthlyIncome: Int
    var monthlyBills: Int
    var monthlyHousehold: Int
    var monthlyBusiness: Int
    var monthlyInvested: Int
    /// Money the user was short at bill time last month (0 if none).
    var lastShortfall: Int
    var shortfallNote: String
    var suggestions: [BucketSuggestion]
    var billRate: Double
    var spendRate: Double
    var householdCategories: [CategoryTotal]
    var headline: String
    var headlineDetail: String
}
