import SwiftUI

/// Kamai Advance with a Key Fact Statement, as RBI's Digital Lending Directions require.
struct AdvanceOfferView: View {
    let offer: LoanOffer
    let accept: () -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var agreed = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: PT.Space.l) {
                    HStack(spacing: PT.Space.m) {
                        PTIconBadge(systemName: "bolt.fill", tint: .white, background: PT.Color.navy, size: 52)
                        TitleText(title: "Kamai Advance", subtitle: "A small advance so \(offer.bucketName.lowercased()) is paid on time", font: PT.Font.title)
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        Text("You get").font(PT.Font.caption).foregroundStyle(PT.Color.inkSecondary)
                        Text(Rupee.format(offer.amount)).font(PT.Font.hero)
                    }

                    PTCard {
                        Text("KEY FACT STATEMENT").font(PT.Font.micro).foregroundStyle(PT.Color.inkSecondary)
                        kfs("Lender", offer.lender)
                        kfs("Amount", Rupee.format(offer.amount))
                        kfs("Fee (all-inclusive)", Rupee.format(offer.fee))
                        kfs("Total to repay", Rupee.format(offer.totalRepayable))
                        kfs("Repayment", "\(Rupee.format(offer.dailyRepayment))/day from your bank")
                        kfs("Paid into", "Your bank account → \(offer.bucketName)")
                        kfs("Cooling-off period", "\(offer.coolingOffDays) day, cancel without penalty")
                    }

                    Label("The loan is paid into your bank account and repaid from it, as RBI digital lending rules require.",
                          systemImage: "checkmark.shield.fill")
                        .font(PT.Font.caption).foregroundStyle(PT.Color.inkSecondary)

                    Toggle("I have read the Key Fact Statement", isOn: $agreed)
                        .font(PT.Font.body).tint(PT.Color.cyan)

                    Text("Prototype: illustrative terms only. Real offers come from a regulated NBFC partner.")
                        .font(PT.Font.micro).foregroundStyle(PT.Color.inkSecondary)
                }
                .padding(PT.Space.l)
            }
            .background(PT.Color.canvas)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) { Button("Not now") { dismiss() } }
            }
            .safeAreaInset(edge: .bottom) {
                Button("Get \(Rupee.format(offer.amount))", action: accept)
                    .buttonStyle(PTPrimaryButtonStyle(color: PT.Color.navy))
                    .disabled(!agreed)
                    .opacity(agreed ? 1 : 0.5)
                    .padding(PT.Space.l)
                    .background(.ultraThinMaterial)
            }
        }
    }

    private func kfs(_ label: String, _ value: String) -> some View {
        HStack(alignment: .top) {
            Text(label).font(PT.Font.caption).foregroundStyle(PT.Color.inkSecondary)
            Spacer()
            Text(value).font(PT.Font.body.weight(.semibold)).multilineTextAlignment(.trailing)
        }
    }
}
