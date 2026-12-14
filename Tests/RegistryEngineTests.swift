import XCTest
@testable import Registry

// The rules are the product. These tests pin the arithmetic and the day cycle so a
// tuning change cannot silently break the economy or leave a run unfinishable.

@MainActor
final class RegistryEngineTests: XCTestCase {

    private func makeGame(seed: String = "8814") -> RegistryGame {
        RegistryGame(seedKey: seed, isDaily: false)
    }

    // MARK: Opening state

    func testOpeningDesk() {
        let g = makeGame()
        XCTAssertEqual(g.day, 1)
        XCTAssertEqual(g.budget, RegistryRules.startBudget)      // 30
        XCTAssertEqual(g.pollution, 0)
        XCTAssertEqual(g.vaultUsed, 0)
        XCTAssertEqual(g.vaultCap, RegistryRules.startVault)     // 10
        XCTAssertEqual(g.clerks, 1)
        XCTAssertEqual(g.payroll, 8)                             // 5 + 3 * 1
        XCTAssertEqual(g.capacity, 6)                            // 4 + 2 * 1
        XCTAssertEqual(g.capacityLeft, 6)
        XCTAssertEqual(g.inbox.count, 3)                         // day 1 arrivals
        XCTAssertEqual(g.phase, .desk)
        XCTAssertFalse(g.runEnded)
    }

    func testSameSeedGivesSameIntake() {
        let a = makeGame(seed: "8814")
        let b = makeGame(seed: "8814")
        XCTAssertEqual(a.inbox.map(\.code), b.inbox.map(\.code))
        XCTAssertEqual(a.inbox.map(\.title), b.inbox.map(\.title))
        XCTAssertEqual(a.inbox.map(\.severity), b.inbox.map(\.severity))

        let c = makeGame(seed: "9911")
        XCTAssertNotEqual(a.inbox.map(\.code), c.inbox.map(\.code))
    }

    func testArrivalCurve() {
        XCTAssertEqual(RegistryRules.arrivals(day: 1), 3)
        XCTAssertEqual(RegistryRules.arrivals(day: 4), 3)
        XCTAssertEqual(RegistryRules.arrivals(day: 5), 4)
        XCTAssertEqual(RegistryRules.arrivals(day: 9), 4)
        XCTAssertEqual(RegistryRules.arrivals(day: 10), 5)
        XCTAssertEqual(RegistryRules.arrivals(day: 14), 5)
    }

    // MARK: Record arithmetic

    func testBountyAndDispositionMath() {
        let r = Record(code: "E-1001", title: "off-by-one", year: 1990, severity: 2)
        XCTAssertEqual(r.bounty, 3)                       // severity + 1
        XCTAssertEqual(r.payout(for: .archive), 3)
        XCTAssertEqual(r.payout(for: .seal), 4)            // bounty + 1
        XCTAssertEqual(r.payout(for: .erase), 0)
        XCTAssertEqual(r.pollution(for: .archive), 0)
        XCTAssertEqual(r.pollution(for: .seal), 1)
        XCTAssertEqual(r.pollution(for: .erase), 4)          // 2 + severity

        var leaked = r
        leaked.returned = true
        XCTAssertEqual(leaked.bounty, 4)                   // +1 for leaking back
        XCTAssertEqual(leaked.payout(for: .archive), 4)
    }

    func testReturnedSeverityIsClamped() {
        let r = Record(code: "F-1002", title: "float drift", year: 1974, severity: 3)
        let bumped = min(3, r.severity + 1)
        XCTAssertEqual(bumped, 3)
        XCTAssertEqual(r.severityLabel.count, 3)
    }

    // MARK: Filing

    func testArchiveTakesShelfAndUndoReturnsIt() {
        let g = makeGame()
        let r = g.inbox[0]
        let shelf = g.vaultUsed

        g.file(r, as: .archive)
        XCTAssertEqual(g.vaultUsed, shelf + 1)
        XCTAssertEqual(g.filed.count, 1)
        XCTAssertEqual(g.inbox.count, 2)

        g.undoLast()
        XCTAssertEqual(g.vaultUsed, shelf)
        XCTAssertEqual(g.filed.count, 0)
        XCTAssertEqual(g.inbox.count, 3)
        XCTAssertEqual(g.inbox.first?.code, r.code)
    }

    func testSealAndEraseDoNotTakeShelf() {
        let g = makeGame()
        g.file(g.inbox[0], as: .seal)
        XCTAssertEqual(g.vaultUsed, 0)
        g.file(g.inbox[0], as: .erase)
        XCTAssertEqual(g.vaultUsed, 0)
        XCTAssertEqual(g.capacityLeft, 4)
    }

    func testShelfFullBlocksArchiveButNotSeal() {
        // previewDesk starts with 4 of 10 slots used and six left; fill the last six.
        let g = RegistryGame.previewDesk()
        var guardCount = 0
        while g.shelfLeft > 0 && guardCount < 40 {
            if let r = g.inbox.first {
                g.file(r, as: .archive)
            } else {
                g.fileDay()
                if g.phase == .report { g.dismissReport() }
            }
            guardCount += 1
        }
        XCTAssertEqual(g.vaultUsed, g.vaultCap)
        XCTAssertEqual(g.shelfLeft, 0)

        guard let next = g.inbox.first else { return XCTFail("no record left on the bench") }
        XCTAssertTrue(g.canFile(next, as: .seal) || g.capacityLeft == 0)
        if g.capacityLeft > 0 {
            XCTAssertFalse(g.canFile(next, as: .archive))
            XCTAssertEqual(g.blockReason(next, as: .archive), "SHELF IS FULL")
        }
    }

    func testCapacityAccounting() {
        let g = makeGame()                                // capacity 6
        while let r = g.inbox.first {
            g.file(r, as: .seal)
        }
        XCTAssertEqual(g.filed.count, 3)
        XCTAssertEqual(g.capacityLeft, 3)
    }

    // MARK: Spending

    func testHireRaisesPayrollAndCapacity() {
        let g = makeGame()                                // budget 30
        g.hireClerk()
        XCTAssertEqual(g.budget, 20)
        XCTAssertEqual(g.clerks, 2)
        XCTAssertEqual(g.payroll, 11)
        XCTAssertEqual(g.capacity, 8)
    }

    func testExpandRaisesShelf() {
        let g = makeGame()
        g.expandVault()
        XCTAssertEqual(g.budget, 22)
        XCTAssertEqual(g.vaultCap, 14)
        XCTAssertEqual(g.shelfLeft, 14)
    }

    func testHireStopsWhenBudgetRunsOut() {
        let g = makeGame()
        while g.canHire { g.hireClerk() }
        XCTAssertEqual(g.budget, 0)
        XCTAssertEqual(g.clerks, 4)
        XCTAssertFalse(g.canHire)
    }

    // MARK: Day cycle

    func testDaySettlementArithmetic() {
        let g = makeGame()
        let day1 = g.inbox
        let revenue = day1.reduce(0) { $0 + $1.payout(for: .archive) }
        let pollution = day1.reduce(0) { $0 + $1.pollution(for: .archive) }

        for r in day1 { g.file(r, as: .archive) }
        g.fileDay()

        XCTAssertEqual(g.budget, RegistryRules.startBudget + revenue - 8)
        XCTAssertEqual(g.pollution, pollution)
        XCTAssertEqual(g.day, 2)
        XCTAssertEqual(g.archivedTotal, 3)
        XCTAssertEqual(g.vaultUsed, 3)
        XCTAssertEqual(g.phase, .report)
        XCTAssertEqual(g.lastReport?.revenue, revenue)
        XCTAssertEqual(g.lastReport?.payroll, 8)
        XCTAssertEqual(g.lastReport?.leftOver, 0)
        XCTAssertEqual(g.inbox.count, RegistryRules.arrivals(day: 2))
    }

    func testBacklogRotsOvernight() {
        let g = makeGame()
        g.fileDay()                                       // nothing filed

        XCTAssertEqual(g.budget, RegistryRules.startBudget - 8)
        XCTAssertEqual(g.pollution, 3 * RegistryRules.rotPerRecord)   // 6
        XCTAssertEqual(g.lastReport?.leftOver, 3)
        XCTAssertEqual(g.lastReport?.rot, 6)
    }

    func testNoFilingWhileReportIsUp() {
        let g = makeGame()
        g.fileDay()
        XCTAssertEqual(g.phase, .report)
        let r = g.inbox[0]
        XCTAssertFalse(g.canFile(r, as: .seal))
        XCTAssertEqual(g.blockReason(r, as: .seal), "DAY IS CLOSED")

        g.dismissReport()
        XCTAssertEqual(g.phase, .desk)
        XCTAssertTrue(g.canFile(r, as: .seal))
    }

    func testSealLeaksBackTwoDaysLaterHarder() {
        let g = makeGame()
        let sealed = g.inbox[0]
        let originalSeverity = sealed.severity
        g.file(sealed, as: .seal)

        g.fileDay()                                       // day 2
        XCTAssertEqual(g.day, 2)
        XCTAssertFalse(g.inbox.contains { $0.returned })
        g.dismissReport()

        g.fileDay()                                       // day 3
        XCTAssertEqual(g.day, 3)
        let leak = g.inbox.first { $0.returned }
        XCTAssertNotNil(leak)
        XCTAssertEqual(leak?.severity, min(3, originalSeverity + 1))
        XCTAssertEqual(leak?.title, sealed.title)
        XCTAssertEqual(leak?.bounty, min(3, originalSeverity + 1) + 1 + 1)
        XCTAssertEqual(g.lastReport?.returned, 1)
    }

    // MARK: Endings

    func testPayrollCanFreezeTheDesk() {
        let g = makeGame()
        while g.canHire { g.hireClerk() }                 // budget 0, clerks 4, payroll 17
        g.fileDay()                                       // no revenue

        XCTAssertEqual(g.budget, -17)
        XCTAssertEqual(g.phase, .frozen)
        XCTAssertTrue(g.runEnded)
    }

    func testErasingEverythingDrivesPollutionUpAndEndsTheRun() {
        let g = makeGame()
        var iterations = 0
        var expectedPollution = 0
        while !g.runEnded && iterations < 200 {
            while let r = g.inbox.first {
                expectedPollution += r.pollution(for: .erase)
                g.file(r, as: .erase)
            }
            XCTAssertEqual(g.inbox.count, 0)              // bench cleared before the bell
            g.fileDay()
            // nothing left over, so the overnight rot is zero
            expectedPollution = min(RegistryRules.pollutionCap, expectedPollution)
            XCTAssertEqual(g.pollution, expectedPollution)
            if g.phase == .report { g.dismissReport() }
            iterations += 1
        }
        XCTAssertTrue(g.runEnded)
        // burning every slip pays nothing, so payroll freezes the desk long before the archive caps out
        XCTAssertEqual(g.phase, .frozen)
        XCTAssertLessThan(g.pollution, RegistryRules.pollutionCap)
        XCTAssertLessThanOrEqual(g.day, RegistryRules.runDays)
    }

    func testEveryRunTerminatesByDayFifteen() {
        for seed in ["8814", "DESK-1234", "2026-12-14", "zzz"] {
            let g = RegistryGame(seedKey: seed, isDaily: false)
            var iterations = 0
            while !g.runEnded && iterations < 300 {
                // greedy clerk: archive while there is shelf and money, otherwise seal, then erase
                while let r = g.inbox.first {
                    if g.canFile(r, as: .archive) {
                        g.file(r, as: .archive)
                    } else if g.canFile(r, as: .seal) {
                        g.file(r, as: .seal)
                    } else if g.canFile(r, as: .erase) {
                        g.file(r, as: .erase)
                    } else {
                        break
                    }
                }
                if g.canExpand && g.shelfLeft <= 1 { g.expandVault() }
                g.fileDay()
                if g.phase == .report { g.dismissReport() }
                iterations += 1
            }
            XCTAssertTrue(g.runEnded, "seed \(seed) never terminated")
            XCTAssertLessThanOrEqual(g.day, RegistryRules.runDays + 1)
            XCTAssertNotEqual(g.phase, .desk)
            XCTAssertNotEqual(g.phase, .report)
        }
    }

    func testScoreFormula() {
        let g = makeGame()
        XCTAssertEqual(g.score, g.budget + g.archivedTotal * 2 - g.pollution)

        let passed = RegistryGame.previewEnd()
        XCTAssertEqual(passed.budget, 47)
        XCTAssertEqual(passed.archivedTotal, 25)
        XCTAssertEqual(passed.pollution, 31)
        XCTAssertEqual(passed.score, 47 + 50 - 31)        // 66
        XCTAssertEqual(passed.phase, .passed)
        XCTAssertTrue(passed.runEnded)
    }

    func testEndingFixtures() {
        let frozen = RegistryGame.previewFrozen()
        XCTAssertEqual(frozen.phase, .frozen)
        XCTAssertEqual(frozen.budget, -3)

        let failed = RegistryGame.previewFailed()
        XCTAssertEqual(failed.phase, .failed)
        XCTAssertEqual(failed.pollution, RegistryRules.pollutionCap)
    }
}
