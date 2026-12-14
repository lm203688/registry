import Foundation

// MARK: - Dispositions
//
// A clerk at the Registry has exactly three ways to close a record. Each one
// trades a different currency: money, shelf space, or the cleanliness of the
// archive itself.

enum Disposition: String, CaseIterable, Identifiable {
    case archive
    case seal
    case erase

    var id: String { rawValue }

    var title: String {
        switch self {
        case .archive: return "ARCHIVE"
        case .seal:    return "SEAL"
        case .erase:   return "ERASE"
        }
    }

    var caption: String {
        switch self {
        case .archive: return "SHELF SLOT"
        case .seal:    return "RETURNS"
        case .erase:   return "NO PAY"
        }
    }

    var detail: String {
        switch self {
        case .archive: return "Pays the full bounty and keeps the paper where the auditors can find it. Costs one shelf slot."
        case .seal:    return "Pays a retainer on top. Takes no shelf space, but the record leaks back in two days with a worse severity."
        case .erase:   return "Pays nothing and leaves the shelf empty — but the archive remembers what you burned."
        }
    }
}

// MARK: - Records

struct Record: Identifiable, Equatable {
    var id: UUID
    var code: String
    var title: String
    var year: Int
    var severity: Int      // 1...3
    var returned: Bool     // a sealed record that leaked back in

    init(id: UUID = UUID(), code: String, title: String, year: Int, severity: Int, returned: Bool = false) {
        self.id = id
        self.code = code
        self.title = title
        self.year = year
        self.severity = severity
        self.returned = returned
    }

    /// The audit bounty printed on the slip.
    var bounty: Int { severity + 1 + (returned ? 1 : 0) }

    /// What the Registry actually pays for this disposition.
    func payout(for disposition: Disposition) -> Int {
        switch disposition {
        case .archive: return bounty
        case .seal:    return bounty + 1
        case .erase:   return 0
        }
    }

    /// Pollution booked when this record is closed this way.
    func pollution(for disposition: Disposition) -> Int {
        switch disposition {
        case .archive: return 0
        case .seal:    return 1
        case .erase:   return 2 + severity
        }
    }

    var severityLabel: String {
        String(repeating: "·", count: severity) + String(repeating: " ", count: max(0, 3 - severity))
    }
}

struct Filing: Identifiable {
    let id = UUID()
    var record: Record
    var disposition: Disposition

    var payout: Int { record.payout(for: disposition) }
    var pollution: Int { record.pollution(for: disposition) }
}

struct SealedRecord {
    var record: Record
    var dueDay: Int
}

// MARK: - Day report

struct DayReport: Identifiable {
    let id = UUID()
    var day: Int
    var revenue: Int
    var payroll: Int
    var rot: Int
    var pollutionAdd: Int
    var archived: Int
    var sealed: Int
    var erased: Int
    var leftOver: Int
    var returned: Int
    var budgetAfter: Int
    var pollutionAfter: Int
}

enum RunPhase: Equatable {
    case desk
    case report
    case passed
    case frozen
    case failed
}

// MARK: - Seeded generator
//
// Same desk every time for a given day key, so a daily run is a fair daily run.

struct RegistryRandom {
    private var state: UInt64

    init(seed: String) {
        var hash: UInt64 = 1469598103934665603
        for byte in seed.utf8 {
            hash = (hash ^ UInt64(byte)) &* 1099511628211
        }
        state = hash == 0 ? 88172645463325252 : hash
    }

    mutating func next() -> UInt64 {
        state ^= state << 13
        state ^= state >> 7
        state ^= state << 17
        return state
    }

    mutating func int(_ bound: Int) -> Int {
        bound <= 0 ? 0 : Int(next() % UInt64(bound))
    }

    mutating func pick<T>(_ items: [T]) -> T {
        items[int(items.count)]
    }
}

// MARK: - Print pool

enum RecordPrint {
    static let titles: [String] = [
        "uninitialised pointer in the ledger sort",
        "off-by-one on the shelf index",
        "float drift in the tax column",
        "duplicate entry filed under two owners",
        "missing bound check on the intake loop",
        "stale cache served to the night shift",
        "timezone shift ate a whole day of receipts",
        "hash collision between two distinct records",
        "null owner after a reassignment",
        "recursive call with no floor",
        "signed and unsigned compared directly",
        "retry loop that never backs off",
        "encoding loss on the 1974 scans",
        "overflow in the storage counter"
    ]

    static func code(using random: inout RegistryRandom, day: Int) -> String {
        let prefix = random.pick(["E", "E", "F", "N"])
        let number = 1000 + day * 37 + random.int(600)
        return "\(prefix)-\(number)"
    }

    static func year(using random: inout RegistryRandom) -> Int {
        1961 + random.int(52)
    }

    static func severity(using random: inout RegistryRandom) -> Int {
        let roll = random.int(10)
        if roll < 4 { return 1 }
        if roll < 8 { return 2 }
        return 3
    }

    static func make(using random: inout RegistryRandom, day: Int, severityFloor: Int = 1) -> Record {
        let severity = min(3, max(severityFloor, severity(using: &random)))
        return Record(
            code: code(using: &random, day: day),
            title: random.pick(titles),
            year: year(using: &random),
            severity: severity
        )
    }
}

// MARK: - Rules

enum RegistryRules {
    static let runDays = 14
    static let startBudget = 30
    static let startVault = 10
    static let vaultStep = 4
    static let vaultCost = 8
    static let clerkCost = 10
    static let basePayroll = 5
    static let clerkPayroll = 3
    static let baseCapacity = 4
    static let clerkCapacity = 2
    static let sealDelay = 2
    static let rotPerRecord = 2
    static let pollutionCap = 100

    static func payroll(clerks: Int) -> Int { basePayroll + clerks * clerkPayroll }
    static func capacity(clerks: Int) -> Int { baseCapacity + clerks * clerkCapacity }
    static func arrivals(day: Int) -> Int {
        if day >= 10 { return 5 }
        if day >= 5 { return 4 }
        return 3
    }
}
