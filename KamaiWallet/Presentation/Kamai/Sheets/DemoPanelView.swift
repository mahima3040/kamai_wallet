import SwiftUI

/// Presenter controls for the hackathon demo: simulate money arriving and days passing.
struct DemoPanelView: View {
    @Environment(WalletStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let hubViewModel: KamaiHubViewModel

    private var isSeller: Bool { store.profile?.earnerType == .dailySeller }
    private var demo: DemoScenarioUseCase { store.dependencies.demo }

    var body: some View {
        NavigationStack {
            List {
                Section("Money in") {
                    if isSeller {
                        action("Customer pays ₹100", "qrcode", "One QR payment → bank") { hubViewModel.receiveQR(100) }
                        action("A full day of sales (₹1,650)", "sun.max.fill", "Many small QR payments") {
                            demo.simulateSalesDay(total: 1_650); done("₹1,650 earned today")
                        }
                    } else {
                        action("Salary arrives", "indianrupeesign.circle.fill", "Opens the payday plan") {
                            dismiss()
                            Task { try? await Task.sleep(for: .milliseconds(400)); hubViewModel.receiveSalary() }
                        }
                    }
                    action("Sister sends ₹2,000", "person.fill", "Personal money, should NOT be split") {
                        dismiss()
                        Task { try? await Task.sleep(for: .milliseconds(400)); hubViewModel.receiveFromFamily(amount: 2_000, sender: "Sister") }
                    }
                }

                Section("Time") {
                    action(isSeller ? "Close the day" : "Next day", "sunrise.fill",
                           isSeller ? "Split today's earnings and move to tomorrow" : "Move to the next day") {
                        _ = store.dependencies.closeDay.execute(); done("Next day")
                    }
                    if isSeller {
                        action("3 rainy days, low sales", "cloud.rain.fill", "Triggers the shortfall alert") {
                            demo.simulateSlowDays(3); done("3 slow days")
                        }
                    }
                    action("Skip 5 days", "forward.fill", isSeller ? "Normal sales, buckets fill, bills autopay" : "Bills autopay on due dates") {
                        if isSeller { demo.simulateNormalDays(5) } else { for _ in 0..<5 { _ = store.dependencies.closeDay.execute() } }
                        done("Skipped 5 days")
                    }
                }

                Section {
                    Text("Prototype only: hardcoded data, simulated calendar, no real money or APIs. Data is saved on the device with SwiftData. To start over, use “Turn off Kamai” or switch account on the Paytm home screen.")
                        .font(PT.Font.caption).foregroundStyle(PT.Color.inkSecondary)
                }
            }
            .navigationTitle("Demo controls")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Done") { dismiss() } } }
        }
    }

    private func action(_ title: String, _ icon: String, _ detail: String, run: @escaping () -> Void) -> some View {
        Button(action: run) {
            HStack(spacing: PT.Space.m) {
                PTIconBadge(systemName: icon, size: 34)
                TitleText(title: title, subtitle: detail, font: PT.Font.body.weight(.semibold))
            }
        }
    }

    private func done(_ message: String) {
        store.refresh()
        store.showToast(message)
        dismiss()
    }
}
