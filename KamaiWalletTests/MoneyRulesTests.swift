import XCTest
@testable import KamaiWallet

final class MoneyRulesTests: XCTestCase {

    private let start = DateMath.dateInCurrentMonth(day: 18, from: DateMath.calendar.date(from: DateComponents(year: 2026, month: 12, day: 1))!)

    private func profile(billRate: Double = 0.3, spendRate: Double = 0.35, spend: Int = 0, cap: Int = 4_000,
                         type: EarnerType = .dailySeller) -> UserProfile {
        UserProfile(name: "Test", earnerType: type, consentGiven: true, setupComplete: true,
                    billRate: billRate, spendRate: spendRate, walletSpendCap: cap,
                    bankBalance: 10_000, spendBalance: spend, savingsBalance: 0,
                    todayEarnings: 0, expectedDailyEarning: 1_600, monthlySalary: 16_000,
                    loanOutstanding: 0, simulatedDate: start, knownPersonalSenders: [])
    }

    private func bucket(_ name: String, target: Int, balance: Int = 0, priority: Int, due: Int) -> Bucket {
        Bucket(id: UUID(), name: name, detail: name, icon: "tray", target: target, balance: balance,
               priority: priority, dueDay: due, payout: .transfer, payee: name, autopay: true, lastPaidMonth: nil)
    }

    // MARK: Split

    func testDailySplitFollowsRatesAndPriority() {
        let buckets = [bucket("Rent", target: 7_000, priority: 1, due: 5),
                       bucket("Money home", target: 4_000, priority: 2, due: 10)]
        let plan = SplitCalculator.daily(earnings: 1_000, profile: profile(), buckets: buckets)
        XCTAssertEqual(plan.bucketTotal, 300)
        XCTAssertEqual(plan.allocations.first?.name, "Rent")
        XCTAssertEqual(plan.allocations.count, 1)
        XCTAssertEqual(plan.toSpend, 350)
        XCTAssertEqual(plan.staysInBank, 350)
        XCTAssertEqual(plan.bucketTotal + plan.toSpend + plan.staysInBank, 1_000)
    }

    func testOverflowMovesToNextBucket() {
        let buckets = [bucket("Rent", target: 7_000, balance: 6_900, priority: 1, due: 5),
                       bucket("Money home", target: 4_000, priority: 2, due: 10)]
        let plan = SplitCalculator.daily(earnings: 1_000, profile: profile(), buckets: buckets)
        XCTAssertEqual(plan.allocations.map(\.amount), [100, 200])
    }

    func testFullBucketsMeanZeroBillShare() {
        let buckets = [bucket("Rent", target: 7_000, balance: 7_000, priority: 1, due: 5)]
        let plan = SplitCalculator.daily(earnings: 1_000, profile: profile(), buckets: buckets)
        XCTAssertEqual(plan.bucketTotal, 0)
        XCTAssertEqual(plan.staysInBank, 650)
    }

    func testWalletSpendCapKeepsExtraInBank() {
        let plan = SplitCalculator.daily(earnings: 1_000, profile: profile(spend: 3_900, cap: 4_000), buckets: [])
        XCTAssertEqual(plan.toSpend, 100)
        XCTAssertEqual(plan.staysInBank, 900)
    }

    func testPaydayFillsAllBucketsFirst() {
        let buckets = [bucket("Rent", target: 5_000, priority: 1, due: 5),
                       bucket("Money home", target: 2_500, priority: 2, due: 7)]
        let plan = SplitCalculator.payday(salary: 16_000, profile: profile(spendRate: 0.35, cap: 5_600, type: .monthlySalary), buckets: buckets)
        XCTAssertEqual(plan.bucketTotal, 7_500)
        XCTAssertEqual(plan.toSpend, 5_600)
        XCTAssertEqual(plan.staysInBank, 2_900)
    }

    // MARK: Forecast

    func testShortfallDetectedOnSlowPace() {
        var p = profile()
        p.expectedDailyEarning = 300
        let buckets = [bucket("Rent", target: 7_000, priority: 1, due: 5)]
        let alert = ShortfallForecaster.check(profile: p, buckets: buckets)
        XCTAssertNotNil(alert)
        XCTAssertEqual(alert?.bucketName, "Rent")
    }

    func testNoShortfallOnNormalPace() {
        let buckets = [bucket("Rent", target: 7_000, priority: 1, due: 5)]
        XCTAssertNil(ShortfallForecaster.check(profile: profile(), buckets: buckets))
    }

    // MARK: Bills

    func testBillPaidFromBucketThenBank() {
        var p = profile()
        var buckets = [bucket("Rent", target: 7_000, balance: 6_000, priority: 1, due: 5)]
        let dueDate = DateMath.nextDueDate(dueDay: 5, from: start)
        let payments = BillScheduler.payDue(on: dueDate, profile: &p, buckets: &buckets)
        XCTAssertEqual(payments.first?.fromBucket, 6_000)
        XCTAssertEqual(payments.first?.fromBank, 1_000)
        XCTAssertEqual(buckets[0].balance, 0)
        XCTAssertEqual(p.bankBalance, 9_000)
        // Not paid twice in the same month.
        XCTAssertTrue(BillScheduler.payDue(on: dueDate, profile: &p, buckets: &buckets).isEmpty)
    }

    // MARK: Analysis

    func testSellerAnalysisFindsBillsAndRate() {
        let history = MockHistoryRepository().history(for: .dailySeller, endingOn: start)
        let result = RuleBasedInsightService().analyze(history: history, type: .dailySeller, today: start)
        XCTAssertEqual(result.monthlyBills, 13_500)
        XCTAssertEqual(result.billRate, 0.3, accuracy: 0.001)
        XCTAssertTrue(result.suggestions.contains { $0.name == "Rent" && $0.dueDay == 5 })
        XCTAssertGreaterThan(result.lastShortfall, 0, "Late rent last month should be flagged")
    }

    func testFamilyMoneyIsNotTreatedAsIncome() {
        let history = MockHistoryRepository().history(for: .dailySeller, endingOn: start)
        let result = RuleBasedInsightService().analyze(history: history, type: .dailySeller, today: start)
        let earnings = history.filter { $0.kind == .businessEarning }.reduce(0) { $0 + $1.amount } / 2
        XCTAssertEqual(result.monthlyIncome, earnings)
    }
}

@MainActor
final class RepositoryFlowTests: XCTestCase {

    func testSetupCloseDayAndPersonalMoney() throws {
        let container = PersistenceSchema.makeContainer(inMemory: true)
        let deps = AppDependencies(context: container.mainContext)
        let start = DateMath.dateInCurrentMonth(day: 18)
        let analysis = deps.analyzeHistory.execute(type: .dailySeller, today: start)
        deps.completeSetup.execute(name: "Ramesh", type: .dailySeller, analysis: analysis,
                                   suggestions: analysis.suggestions, billRate: analysis.billRate, startDate: start)

        _ = deps.recordIncoming.execute(amount: 1_000, source: .businessQR(customer: "C"))
        let outcome = deps.recordIncoming.execute(amount: 2_000, source: .person(name: "Sister"))
        guard case .needsConfirmation(let pending) = outcome else { return XCTFail("Expected a question") }
        deps.recordIncoming.confirm(pending, isEarning: false, remember: true)

        let before = try XCTUnwrap(deps.repository.loadProfile())
        XCTAssertEqual(before.todayEarnings, 1_000, "Family money must not count as earnings")

        let result = try XCTUnwrap(deps.closeDay.execute())
        XCTAssertEqual(result.plan.total, 1_000)
        let after = try XCTUnwrap(deps.repository.loadProfile())
        XCTAssertEqual(after.todayEarnings, 0)
        XCTAssertEqual(deps.repository.loadBuckets().reduce(0) { $0 + $1.balance }, 300)

        // Sister is remembered: the next transfer is not questioned.
        XCTAssertEqual(deps.recordIncoming.execute(amount: 500, source: .person(name: "Sister")), .personal)
    }
}

final class SalariedAnalysisTests: XCTestCase {
    func testSalariedAnalysisSeesFullSalaryAndBorrowing() {
        let payday = DateMath.calendar.date(from: DateComponents(year: 2026, month: 12, day: 1, hour: 9))!
        let history = MockHistoryRepository().history(for: .monthlySalary, endingOn: payday)
        let result = RuleBasedInsightService().analyze(history: history, type: .monthlySalary, today: payday)
        XCTAssertEqual(result.monthlyIncome, 16_000)
        XCTAssertEqual(result.monthlyBills, 9_899)
        XCTAssertEqual(result.lastShortfall, 2_000)
    }
}

final class FormattingTests: XCTestCase {
    func testOrdinals() {
        XCTAssertEqual([1, 2, 3, 4, 11, 12, 13, 21, 22, 23].map(DateText.ordinal),
                       ["1st", "2nd", "3rd", "4th", "11th", "12th", "13th", "21st", "22nd", "23rd"])
    }

    func testIndianGrouping() {
        XCTAssertEqual(Rupee.format(125_000), "₹1,25,000")
    }
}
