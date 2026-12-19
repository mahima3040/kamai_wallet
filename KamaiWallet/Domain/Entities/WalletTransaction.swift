import Foundation

enum TransactionKind: String, Codable {
    case earning        // business QR or salary
    case personalIn     // family money, never split
    case spend          // paid a merchant
    case billPaid       // bucket paid out
    case walletLoad     // bank -> wallet (daily close or payday)
    case bucketToBank   // released back to bank
    case loanIn         // Kamai Advance, paid into bank
    case loanRepay
    case invest         // bank -> savings
}

enum MoneyPlace: String, Codable {
    case bank, wallet, savings

    var title: String {
        switch self {
        case .bank: return "Bank"
        case .wallet: return "Wallet"
        case .savings: return "Savings"
        }
    }
}

struct WalletTransaction: Identifiable, Equatable {
    let id: UUID
    var date: Date
    var title: String
    var subtitle: String
    var amount: Int
    var kind: TransactionKind
    var place: MoneyPlace
    var isCredit: Bool
    var category: String?

    init(id: UUID = UUID(), date: Date, title: String, subtitle: String, amount: Int,
         kind: TransactionKind, place: MoneyPlace, isCredit: Bool, category: String? = nil) {
        self.id = id
        self.date = date
        self.title = title
        self.subtitle = subtitle
        self.amount = amount
        self.kind = kind
        self.place = place
        self.isCredit = isCredit
        self.category = category
    }
}
