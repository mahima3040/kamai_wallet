import SwiftUI

/// Design tokens modelled on Paytm's visual language: navy and cyan brand colours,
/// light grey canvas, white rounded cards, clear money typography.
enum PT {
    enum Color {
        static let navy = SwiftUI.Color(hex: 0x002E6E)
        static let cyan = SwiftUI.Color(hex: 0x00BAF2)
        static let blue = SwiftUI.Color(hex: 0x0A77C2)
        static let canvas = SwiftUI.Color(hex: 0xF5F7FA)
        static let card = SwiftUI.Color.white
        static let ink = SwiftUI.Color(hex: 0x101828)
        static let inkSecondary = SwiftUI.Color(hex: 0x667085)
        static let line = SwiftUI.Color(hex: 0xE4E7EC)
        static let cyanTint = SwiftUI.Color(hex: 0xE6F8FE)
        static let navyTint = SwiftUI.Color(hex: 0xE8EEF7)
        static let success = SwiftUI.Color(hex: 0x12B76A)
        static let successTint = SwiftUI.Color(hex: 0xE7F8EF)
        static let warning = SwiftUI.Color(hex: 0xF79009)
        static let warningTint = SwiftUI.Color(hex: 0xFFF4E5)
        static let danger = SwiftUI.Color(hex: 0xF04438)
        static let dangerTint = SwiftUI.Color(hex: 0xFEECEB)

        // The three money places always use the same colour everywhere in the app.
        static let bank = navy
        static let wallet = cyan
        static let savings = success
    }

    enum Radius {
        static let small: CGFloat = 8
        static let medium: CGFloat = 12
        static let large: CGFloat = 16
    }

    enum Space {
        static let xs: CGFloat = 4
        static let s: CGFloat = 8
        static let m: CGFloat = 12
        static let l: CGFloat = 16
        static let xl: CGFloat = 24
    }

    enum Font {
        static let hero = SwiftUI.Font.system(size: 40, weight: .bold, design: .rounded)
        static let amountLarge = SwiftUI.Font.system(size: 28, weight: .bold, design: .rounded)
        static let amount = SwiftUI.Font.system(size: 20, weight: .bold, design: .rounded)
        static let title = SwiftUI.Font.system(size: 20, weight: .bold)
        static let headline = SwiftUI.Font.system(size: 16, weight: .semibold)
        static let body = SwiftUI.Font.system(size: 15)
        static let caption = SwiftUI.Font.system(size: 13)
        static let micro = SwiftUI.Font.system(size: 11, weight: .medium)
    }

    static let headerGradient = LinearGradient(colors: [Color.navy, Color.blue],
                                               startPoint: .topLeading, endPoint: .bottomTrailing)
}

extension Color {
    init(hex: UInt32) {
        self.init(red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255)
    }
}

extension MoneyPlace {
    var color: Color {
        switch self {
        case .bank: return PT.Color.bank
        case .wallet: return PT.Color.wallet
        case .savings: return PT.Color.savings
        }
    }
    var icon: String {
        switch self {
        case .bank: return "building.columns.fill"
        case .wallet: return "wallet.pass.fill"
        case .savings: return "leaf.fill"
        }
    }
}
