import Foundation

/// How the user earns. Drives how money is split.
enum EarnerType: String, Codable, CaseIterable, Identifiable {
    /// Street seller paid in small amounts all day through a business QR.
    case dailySeller
    /// Employee paid once a month (salary).
    case monthlySalary

    var id: String { rawValue }
}

/// The user and the three places their money lives:
/// bank (business money), wallet (this month's money), savings (future money).
struct UserProfile: Equatable {
    var name: String
    var earnerType: EarnerType
    var consentGiven: Bool
    var setupComplete: Bool

    /// Share of each earning set aside for bill buckets (0...1).
    var billRate: Double
    /// Share of each earning moved to "Ready to spend" (0...1).
    var spendRate: Double
    /// Kamai's own ceiling for Ready to spend, so the wallet only ever holds this month's money.
    var walletSpendCap: Int

    var bankBalance: Int
    /// Wallet: Ready to spend.
    var spendBalance: Int
    var savingsBalance: Int

    /// Business QR earnings since the last "close the day" (still in the bank).
    var todayEarnings: Int
    /// Moving average used by the shortfall forecast.
    var expectedDailyEarning: Int
    var monthlySalary: Int

    var loanOutstanding: Int
    /// The prototype runs on a simulated calendar so a whole month can be demoed in minutes.
    var simulatedDate: Date
    /// Senders the user said are family, not earnings. Their money is never split.
    var knownPersonalSenders: [String]

    var walletTotal: Int { spendBalance }
}
