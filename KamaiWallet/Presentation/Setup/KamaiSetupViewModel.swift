import SwiftUI
import Observation

/// Kamai setup, launched from inside the Paytm app. No sign-up or persona questions:
/// Paytm already knows who the user is and how they get paid.
@MainActor
@Observable
final class KamaiSetupViewModel {
    enum Step: Int, CaseIterable {
        case intro, analysing, insight, buckets, split, done
    }

    struct AnalysisStage: Identifiable {
        let id: Int
        let title: String
        let icon: String
    }

    let store: WalletStore
    private var dependencies: AppDependencies { store.dependencies }

    var step: Step = .intro
    var consent = false
    var analysis: AnalysisResult?
    var suggestions: [BucketSuggestion] = []
    var billRate: Double = 0.3
    var completedStages: Int = 0

    var earnerType: EarnerType { store.account.type }
    var name: String { store.account.firstName }

    var stages: [AnalysisStage] {
        [
            AnalysisStage(id: 0, title: earnerType == .dailySeller ? "Reading your QR collections" : "Reading your salary credits", icon: "qrcode"),
            AnalysisStage(id: 1, title: "Finding rent and recurring bills", icon: "doc.text.fill"),
            AnalysisStage(id: 2, title: "Checking savings and investments", icon: "leaf.fill"),
        ]
    }

    init(store: WalletStore) {
        self.store = store
        #if DEBUG
        if let name = DebugLaunch.value("setup"), let target = Step.allCases.first(where: { "\($0)" == name }) {
            consent = true
            if target.rawValue >= Step.insight.rawValue { loadAnalysis() }
            completedStages = target == .analysing ? 2 : 0
            step = target
        }
        #endif
    }

    /// Sellers start mid-month (after this month's bills are paid); salaried users start on payday.
    static func startDate(for type: EarnerType) -> Date {
        DateMath.dateInCurrentMonth(day: type == .dailySeller ? 18 : 1)
    }

    var startDate: Date { KamaiSetupViewModel.startDate(for: earnerType) }

    // MARK: Derived

    var selectedBills: Int { suggestions.filter(\.selected).reduce(0) { $0 + $1.monthlyAmount } }

    var exactBillRate: Double {
        guard let analysis, analysis.monthlyIncome > 0 else { return 0 }
        return Double(selectedBills) / Double(analysis.monthlyIncome)
    }

    var minimumBillRate: Double { max(0.05, (exactBillRate * 20).rounded(.up) / 20) }

    var spendRate: Double {
        guard let analysis else { return 0.35 }
        if earnerType == .monthlySalary {
            let left = Double(analysis.monthlyIncome - selectedBills) / Double(max(analysis.monthlyIncome, 1))
            return max(0.1, (left * 20).rounded(.down) / 20)
        }
        return min(analysis.spendRate, max(0, 1 - billRate))
    }

    /// Example split shown to the user: per ₹100 for sellers, per salary for salaried users.
    var exampleAmount: Int { earnerType == .dailySeller ? 100 : (analysis?.monthlyIncome ?? 0) }
    var exampleBills: Int {
        earnerType == .dailySeller ? Int((Double(exampleAmount) * billRate).rounded()) : min(selectedBills, exampleAmount)
    }
    var exampleSpend: Int { min(exampleAmount - exampleBills, Int((Double(exampleAmount) * spendRate).rounded())) }
    var exampleBank: Int { exampleAmount - exampleBills - exampleSpend }

    var progress: Double { Double(step.rawValue) / Double(Step.allCases.count - 1) }

    // MARK: Intents

    func next() {
        guard let nextStep = Step(rawValue: step.rawValue + 1) else { return }
        withAnimation(.easeInOut) { step = nextStep }
        if nextStep == .analysing { Task { await runAnalysis() } }
    }

    func back() {
        switch step {
        case .insight: withAnimation(.easeInOut) { step = .intro }
        case .buckets, .split: withAnimation(.easeInOut) { step = Step(rawValue: step.rawValue - 1) ?? .intro }
        default: break
        }
    }

    private func loadAnalysis() {
        let result = dependencies.analyzeHistory.execute(type: earnerType, today: startDate)
        analysis = result
        suggestions = result.suggestions
        billRate = earnerType == .dailySeller ? result.billRate : 1
    }

    func runAnalysis() async {
        completedStages = 0
        for index in stages.indices {
            try? await Task.sleep(for: .milliseconds(700))
            withAnimation { completedStages = index + 1 }
        }
        loadAnalysis()
        try? await Task.sleep(for: .milliseconds(350))
        withAnimation(.easeInOut) { step = .insight }
    }

    func toggle(_ suggestion: BucketSuggestion) {
        guard let i = suggestions.firstIndex(where: { $0.id == suggestion.id }) else { return }
        suggestions[i].selected.toggle()
        if earnerType == .dailySeller { billRate = max(billRate, minimumBillRate) }
    }

    func setAmount(_ amount: Int, for suggestion: BucketSuggestion) {
        guard let i = suggestions.firstIndex(where: { $0.id == suggestion.id }) else { return }
        suggestions[i].monthlyAmount = max(0, amount)
        if earnerType == .dailySeller { billRate = max(billRate, minimumBillRate) }
    }

    func turnOn() {
        guard var analysis else { return }
        analysis.spendRate = spendRate
        dependencies.completeSetup.execute(name: name, type: earnerType, analysis: analysis,
                                           suggestions: suggestions,
                                           billRate: earnerType == .dailySeller ? billRate : 1,
                                           startDate: startDate)
        withAnimation(.easeInOut) { step = .done }
    }

    /// Close setup and open the Kamai screen inside Paytm.
    func openKamai() {
        store.refresh()
        store.showSetup = false
        store.path = [.hub]
    }
}
