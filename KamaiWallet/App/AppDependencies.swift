import Foundation
import SwiftData

/// Composition root: the only place that knows concrete types. Swap the mock history and the
/// rule-based insight service for real APIs/LLM later without touching Domain or Presentation.
@MainActor
final class AppDependencies {
    let repository: WalletRepository
    let analyzeHistory: AnalyzeHistoryUseCase
    let completeSetup: CompleteSetupUseCase
    let recordIncoming: RecordIncomingUseCase
    let closeDay: CloseDayUseCase
    let applyPayday: ApplyPaydayUseCase
    let payMerchant: PayMerchantUseCase
    let manageBuckets: ManageBucketsUseCase
    let advance: KamaiAdvanceUseCase
    let savings: SavingsUseCase
    let demo: DemoScenarioUseCase

    init(context: ModelContext) {
        let repository = SwiftDataWalletRepository(context: context)
        self.repository = repository
        analyzeHistory = AnalyzeHistoryUseCase(history: MockHistoryRepository(), insights: RuleBasedInsightService())
        completeSetup = CompleteSetupUseCase(repository: repository)
        recordIncoming = RecordIncomingUseCase(repository: repository)
        closeDay = CloseDayUseCase(repository: repository)
        applyPayday = ApplyPaydayUseCase(repository: repository)
        payMerchant = PayMerchantUseCase(repository: repository)
        manageBuckets = ManageBucketsUseCase(repository: repository)
        advance = KamaiAdvanceUseCase(repository: repository)
        savings = SavingsUseCase(repository: repository)
        demo = DemoScenarioUseCase(repository: repository, incoming: recordIncoming, closeDay: closeDay)
    }
}
