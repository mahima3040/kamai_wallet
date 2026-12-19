import Foundation

/// Indian rupee formatting with lakh grouping: ₹1,25,000.
enum Rupee {
    private static let formatter: NumberFormatter = {
        let f = NumberFormatter()
        f.numberStyle = .decimal
        f.locale = Locale(identifier: "en_IN")
        f.maximumFractionDigits = 0
        return f
    }()

    static func format(_ amount: Int) -> String {
        let sign = amount < 0 ? "-" : ""
        return "\(sign)₹" + (formatter.string(from: NSNumber(value: abs(amount))) ?? "\(abs(amount))")
    }

    static func percent(_ rate: Double) -> String { "\(Int((rate * 100).rounded()))%" }
}

enum DateText {
    private static func make(_ format: String) -> DateFormatter {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_IN")
        f.dateFormat = format
        return f
    }
    private static let dayMonth = make("d MMM")
    private static let full = make("EEE, d MMM")

    static func short(_ date: Date) -> String { dayMonth.string(from: date) }
    static func long(_ date: Date) -> String { full.string(from: date) }

    /// 1st, 2nd, 3rd, 4th… 11th, 12th, 13th, 21st
    static func ordinal(_ day: Int) -> String {
        let suffix: String
        switch (day % 10, day % 100) {
        case (_, 11...13): suffix = "th"
        case (1, _): suffix = "st"
        case (2, _): suffix = "nd"
        case (3, _): suffix = "rd"
        default: suffix = "th"
        }
        return "\(day)\(suffix)"
    }
}
