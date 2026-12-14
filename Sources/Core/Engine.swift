import Foundation
import SwiftUI

@MainActor
final class RegistryGame: ObservableObject {

    // MARK: Identity
    let seedKey: String
    let isDaily: Bool

    // MARK: Published state
    @Published private(set) var day: Int = 1
    @Published private(set) var budget: Int = RegistryRules.startBudget
    @Published private(set) var pollution: Int = 0
    @Published private(set) var vaultUsed: Int = 0
    @Published private(set) var vaultCap: Int = RegistryRules.startVault
    @Published private(set) var clerks: Int = 1
    @Published private(set) var inbox: [Record] = []
    @Published private(set) var filed: [Filing] = []
    @Published private(set) var sealedPending: [SealedRecord] = []
    @Published private(set) var archivedTotal: Int = 0
    @Published private(set) var erasedTotal: Int = 0
    @Published private(set) var phase: RunPhase = .desk
    @Published private(set) var lastReport: DayReport?
    @Published private(set) var logLine: String = ""

    private var random: RegistryRandom

    // MARK: Derived
    var capacity: Int { RegistryRules.capacity(clerks: clerks) }
    var capacityLeft: Int { max(0, capacity - filed.count) }
    var payroll: Int { RegistryRules.payroll(clerks: clerks) }
    var shelfLeft: Int { max(0, vaultCap - vaultUsed) }
    var pollutionCap: Int { RegistryRules.pollutionCap }

    var score: Int {
        budget + archivedTotal * 2 - pollution
    }

    var runEnded: Bool {
        switch phase {
        case .passed, .frozen, .failed: return true
        default: return false
        }
    }

    // MARK: Init
    init(seedKey: String = RegistryGame.todayKey(), isDaily: Bool = true) {
        self.seedKey = seedKey
        self.isDaily = isDaily
        self.random = RegistryRandom(seed: seedKey)
        self.inbox = RegistryGame.makeArrivals(day: 1, random: &self.random)
        self.logLine = "FIRST INTAKE · THREE RECORDS ON THE BENCH"
    }

    nonisolated static func todayKey() -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: Date())
    }

    private static func makeArrivals(day: Int, random: inout RegistryRandom) -> [Record] {
        let count = RegistryRules.arrivals(day: day)
        return (0..<count).map { _ in
            RecordPrint.make(using: &random, day: day)
        }
    }

    // MARK: Can this record be closed this way?
    func canFile(_ record: Record, as disposition: Disposition) -> Bool {
        guard phase == .desk else { return false }
        guard capacityLeft > 0 else { return false }
        if disposition == .archive && shelfLeft <= 0 { return false }
        return true
    }

    func blockReason(_ record: Record, as disposition: Disposition) -> String? {
        if phase != .desk { return "DAY IS CLOSED" }
        if capacityLeft <= 0 { return "CLERKS ARE FULL" }
        if disposition == .archive && shelfLeft <= 0 { return "SHELF IS FULL" }
        return nil
    }

    // MARK: Filing
    func file(_ record: Record, as disposition: Disposition) {
        guard canFile(record, as: disposition) else {
            Tap.missed()
            return
        }
        filed.append(Filing(record: record, disposition: disposition))
        inbox.removeAll { $0.id == record.id }
        if disposition == .archive { vaultUsed += 1 }
        Tap.ok()
        switch disposition {
        case .archive:
            logLine = "\(record.code) ON THE SHELF · +\(record.payout(for: .archive)) BUDGET"
        case .seal:
            logLine = "\(record.code) SEALED · BACK IN \(RegistryRules.sealDelay) DAYS"
        case .erase:
            logLine = "\(record.code) BURNED · +\(record.pollution(for: .erase)) POLLUTION"
        }
    }

    func undoLast() {
        guard phase == .desk, let last = filed.popLast() else { return }
        if last.disposition == .archive { vaultUsed = max(0, vaultUsed - 1) }
        inbox.insert(last.record, at: 0)
        Tap.ok()
        logLine = "\(last.record.code) BACK ON THE BENCH"
    }

    // MARK: Spending
    var canHire: Bool { phase == .desk && budget >= RegistryRules.clerkCost }
    var canExpand: Bool { phase == .desk && budget >= RegistryRules.vaultCost }

    func hireClerk() {
        guard canHire else { Tap.missed(); return }
        budget -= RegistryRules.clerkCost
        clerks += 1
        Tap.settle()
        logLine = "CLERK \(clerks) HIRED · PAYROLL NOW \(RegistryRules.payroll(clerks: clerks))"
    }

    func expandVault() {
        guard canExpand else { Tap.missed(); return }
        budget -= RegistryRules.vaultCost
        vaultCap += RegistryRules.vaultStep
        Tap.settle()
        logLine = "SHELF EXTENDED · \(vaultCap) SLOTS"
    }

    // MARK: Close the day
    func fileDay() {
        guard phase == .desk else { return }

        var revenue = 0
        var pollutionAdd = 0
        var archived = 0
        var sealed = 0
        var erased = 0

        for filing in filed {
            revenue += filing.payout
            pollutionAdd += filing.pollution
            switch filing.disposition {
            case .archive:
                archived += 1
            case .seal:
                sealed += 1
                let due = day + RegistryRules.sealDelay
                sealedPending.append(SealedRecord(record: filing.record, dueDay: due))
            case .erase:
                erased += 1
            }
        }

        let payrollPaid = payroll
        let leftOver = inbox.count
        let rot = leftOver * RegistryRules.rotPerRecord

        budget += revenue - payrollPaid
        pollution = min(pollutionCap, pollution + pollutionAdd + rot)
        archivedTotal += archived
        erasedTotal += erased

        lastReport = DayReport(
            day: day,
            revenue: revenue,
            payroll: payrollPaid,
            rot: rot,
            pollutionAdd: pollutionAdd,
            archived: archived,
            sealed: sealed,
            erased: erased,
            leftOver: leftOver,
            returned: 0,
            budgetAfter: budget,
            pollutionAfter: pollution
        )

        day += 1
        filed.removeAll()

        // Sealed paper leaks back in two days later, harder.
        var returnedRecords: [Record] = []
        var stillPending: [SealedRecord] = []
        for entry in sealedPending {
            if entry.dueDay <= day {
                var copy = entry.record
                copy.returned = true
                copy.severity = min(3, copy.severity + 1)
                copy.id = UUID()
                returnedRecords.append(copy)
            } else {
                stillPending.append(entry)
            }
        }
        sealedPending = stillPending

        if var report = lastReport, !returnedRecords.isEmpty {
            report.returned = returnedRecords.count
            lastReport = report
        }

        if budget < 0 {
            phase = .frozen
            logLine = "BUDGET BELOW ZERO · THE DESK IS CLOSED"
            Tap.missed()
            return
        }
        if pollution >= pollutionCap {
            phase = .failed
            logLine = "ARCHIVE UNCLEANABLE · FINAL AUDIT FAILED"
            Tap.missed()
            return
        }
        if day > RegistryRules.runDays {
            phase = .passed
            logLine = "FOURTEEN DAYS SURVIVED · FINAL AUDIT FILED"
            Tap.settle()
            return
        }

        inbox = returnedRecords + RegistryGame.makeArrivals(day: day, random: &random)
        if !returnedRecords.isEmpty {
            logLine = "\(returnedRecords.count) SEALED RECORD(S) LEAKED BACK"
        } else {
            logLine = "DAY \(day) · \(RegistryRules.arrivals(day: day)) RECORDS IN"
        }
        phase = .report
        Tap.settle()
    }

    // MARK: Overlay dismissal
    func dismissReport() {
        if phase == .report { phase = .desk }
    }

    // MARK: Preview fixtures
    static func previewDesk() -> RegistryGame {
        let game = RegistryGame(seedKey: "8814", isDaily: false)
        game.day = 4
        game.budget = 21
        game.pollution = 18
        game.vaultUsed = 4
        game.clerkPreview(2)
        game.inbox = [
            Record(code: "E-1174", title: "off-by-one on the shelf index", year: 1988, severity: 2),
            Record(code: "F-2043", title: "float drift in the tax column", year: 1974, severity: 3),
            Record(code: "N-1190", title: "null owner after a reassignment", year: 2011, severity: 1)
        ]
        game.logLine = "E-1174 WAITING · SHELF HAS 6 SLOTS"
        return game
    }

    static func previewFiled() -> RegistryGame {
        let game = previewDesk()
        if let first = game.inbox.first {
            game.file(first, as: .archive)
        }
        if let next = game.inbox.first {
            game.file(next, as: .seal)
        }
        return game
    }

    static func previewReport() -> RegistryGame {
        let game = previewDesk()
        if let first = game.inbox.first { game.file(first, as: .archive) }
        if let next = game.inbox.first { game.file(next, as: .seal) }
        if let next = game.inbox.first { game.file(next, as: .erase) }
        game.fileDay()
        return game
    }

    static func previewEnd() -> RegistryGame {
        let game = RegistryGame(seedKey: "8814", isDaily: false)
        game.day = 15
        game.budget = 47
        game.pollution = 31
        game.archivedTotal = 25
        game.erasedTotal = 4
        game.vaultUsed = 9
        game.phase = .passed
        return game
    }

    static func previewFrozen() -> RegistryGame {
        let game = RegistryGame(seedKey: "8814", isDaily: false)
        game.day = 9
        game.budget = -3
        game.pollution = 22
        game.archivedTotal = 11
        game.erasedTotal = 6
        game.vaultUsed = 7
        game.vaultCap = 14
        game.clerkPreview(3)
        game.phase = .frozen
        game.logLine = "BUDGET BELOW ZERO · THE DESK IS CLOSED"
        return game
    }

    static func previewFailed() -> RegistryGame {
        let game = RegistryGame(seedKey: "8814", isDaily: false)
        game.day = 11
        game.budget = 18
        game.pollution = RegistryRules.pollutionCap
        game.archivedTotal = 9
        game.erasedTotal = 21
        game.vaultUsed = 5
        game.clerkPreview(4)
        game.phase = .failed
        game.logLine = "ARCHIVE UNCLEANABLE · FINAL AUDIT FAILED"
        return game
    }

    // Test-only helper used by the preview fixtures above.
    func clerkPreview(_ value: Int) {
        clerks = value
    }
}
