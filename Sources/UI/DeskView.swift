import SwiftUI

struct DeskView: View {
    @ObservedObject var game: RegistryGame
    var onExit: () -> Void = {}

    var body: some View {
        ZStack {
            Ink.ground.ignoresSafeArea()

            VStack(spacing: 0) {
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 18) {
                        header
                        statusRow
                        SheetRule()
                        inboxHeader
                        inboxList
                        if !game.filed.isEmpty {
                            filedStrip
                        }
                        SheetRule()
                        ledgerRow
                        ledgerBook
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 18)
                    .padding(.bottom, 12)
                }

                footer
            }
            .frame(maxWidth: 620)
            .frame(maxWidth: .infinity)

            if let report = game.lastReport, game.phase == .report {
                DayReportOverlay(game: game, report: report)
            }
            if game.runEnded {
                EndOverlay(game: game, onExit: onExit)
            }
        }
    }

    // MARK: Header

    private var header: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 4) {
                Text("THE REGISTRY")
                    .font(Face.mono(17, weight: .semibold))
                    .tracking(3)
                    .foregroundStyle(Ink.body)
                Text(game.isDaily ? "DAILY LEDGER · \(game.seedKey)" : "DESK RUN · \(game.seedKey)")
                    .font(Face.label(10))
                    .tracking(1.4)
                    .foregroundStyle(Ink.dim)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 4) {
                Text("DAY \(String(format: "%02d", min(game.day, RegistryRules.runDays))) / \(RegistryRules.runDays)")
                    .font(Face.mono(13, weight: .medium))
                    .foregroundStyle(Ink.accent)
                Text("CLERKS \(game.clerks) · CAP \(game.filed.count)/\(game.capacity)")
                    .font(Face.label(10))
                    .foregroundStyle(Ink.dim)
            }
        }
    }

    // MARK: Meters

    private var statusRow: some View {
        HStack(spacing: 10) {
            StatCell(label: "BUDGET", value: "\(game.budget)", tint: game.budget < 8 ? Ink.alarm : Ink.accent, fraction: CGFloat(max(0, min(game.budget, 40))) / 40)
            StatCell(label: "SHELF", value: "\(game.vaultUsed)/\(game.vaultCap)", tint: Ink.latent, fraction: CGFloat(game.vaultUsed) / CGFloat(max(1, game.vaultCap)))
            StatCell(label: "POLLUTION", value: "\(game.pollution)", tint: game.pollution > 60 ? Ink.alarm : Ink.ok, fraction: CGFloat(game.pollution) / CGFloat(RegistryRules.pollutionCap))
        }
    }

    // MARK: Inbox

    private var inboxHeader: some View {
        HStack(alignment: .firstTextBaseline) {
            Caption(text: "INBOX · \(game.inbox.count) RECORD\(game.inbox.count == 1 ? "" : "S")")
            Spacer()
            Text(game.logLine)
                .font(Face.label(10))
                .foregroundStyle(Ink.dim)
                .lineLimit(1)
        }
    }

    private var inboxList: some View {
        VStack(spacing: 10) {
            ForEach(game.inbox) { record in
                RecordRow(game: game, record: record)
            }
            if game.inbox.isEmpty {
                VStack(spacing: 8) {
                    Text("BENCH CLEAR")
                        .font(Face.mono(14, weight: .medium))
                        .tracking(2)
                        .foregroundStyle(Ink.dim)
                    Text("\(game.filed.count) closed · \(game.capacityLeft) clerk slot\(game.capacityLeft == 1 ? "" : "s") left")
                        .font(Face.label(11))
                        .foregroundStyle(Ink.dim)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 26)
                .background(Ink.panel)
                .overlay(RoundedRectangle(cornerRadius: 2).stroke(Ink.rule, lineWidth: 1))
            }
        }
    }

    private var filedStrip: some View {
        VStack(alignment: .leading, spacing: 8) {
            Caption(text: "FILED TODAY")
            HStack(spacing: 6) {
                ForEach(game.filed) { filing in
                    Text("\(filing.record.code) \(filing.disposition.title)")
                        .font(Face.label(10))
                        .foregroundStyle(tint(for: filing.disposition))
                        .padding(.horizontal, 7)
                        .padding(.vertical, 5)
                        .overlay(RoundedRectangle(cornerRadius: 2).stroke(Ink.rule, lineWidth: 1))
                }
                Spacer(minLength: 0)
            }
            if game.phase == .desk && !game.filed.isEmpty {
                Button(action: { game.undoLast() }) {
                    Text("UNDO LAST")
                        .font(Face.label(10))
                        .foregroundStyle(Ink.dim)
                }
                .buttonStyle(.plain)
            }
        }
    }

    // MARK: Ledger

    private var ledgerRow: some View {
        HStack(spacing: 10) {
            LedgerButton(
                title: "EXPAND SHELF",
                detail: "-\(RegistryRules.vaultCost) · +\(RegistryRules.vaultStep) SLOTS",
                enabled: game.canExpand,
                action: { game.expandVault() }
            )
            LedgerButton(
                title: "HIRE CLERK",
                detail: "-\(RegistryRules.clerkCost) · PAYROLL +\(RegistryRules.clerkPayroll)",
                enabled: game.canHire,
                action: { game.hireClerk() }
            )
        }
    }

    // MARK: Ledger book

    private var ledgerBook: some View {
        VStack(alignment: .leading, spacing: 8) {
            Caption(text: "LEDGER BOOK")
            bookRow("DAYS HELD", "\(min(game.day - 1, RegistryRules.runDays))")
            bookRow("ARCHIVED TOTAL", "\(game.archivedTotal)")
            bookRow("ERASED TOTAL", "\(game.erasedTotal)")
            bookRow("PAYROLL PER DAY", "\(game.payroll)")
            bookRow("SHELF SLOTS", "\(game.vaultUsed) OF \(game.vaultCap)")
            SheetRule()
            HStack(alignment: .firstTextBaseline) {
                Text("PROJECTED AUDIT")
                    .font(Face.label(10))
                    .tracking(1.2)
                    .foregroundStyle(Ink.dim)
                Spacer()
                Text("\(game.score)")
                    .font(Face.mono(16, weight: .medium))
                    .foregroundStyle(game.score >= 0 ? Ink.accent : Ink.alarm)
            }
        }
        .padding(14)
        .background(Ink.panel)
        .overlay(RoundedRectangle(cornerRadius: 2).stroke(Ink.rule, lineWidth: 1))
    }

    private func bookRow(_ title: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .font(Face.label(10))
                .tracking(1.2)
                .foregroundStyle(Ink.dim)
            Spacer()
            Text(value)
                .font(Face.mono(12, weight: .medium))
                .foregroundStyle(Ink.body)
        }
    }

    // MARK: Footer

    private var footer: some View {
        VStack(spacing: 8) {
            SheetRule()
            HStack {
                Text("PAYROLL \(game.payroll) · BACKLOG ROTS \(RegistryRules.rotPerRecord)/RECORD")
                    .font(Face.label(10))
                    .foregroundStyle(Ink.dim)
                Spacer()
                Text("OPEN \(game.capacityLeft) SLOT\(game.capacityLeft == 1 ? "" : "S")")
                    .font(Face.label(10))
                    .foregroundStyle(game.capacityLeft > 0 ? Ink.accent : Ink.alarm)
            }
            .padding(.horizontal, 20)

            InstrumentButton(
                title: game.filed.isEmpty ? "FILE THE DAY" : "FILE THE DAY · \(game.filed.count) CLOSED",
                enabled: true,
                action: { game.fileDay() }
            )
            .padding(.horizontal, 20)
            .padding(.bottom, 10)
        }
        .background(Ink.ground)
    }

    private func tint(for disposition: Disposition) -> Color {
        switch disposition {
        case .archive: return Ink.accent
        case .seal:    return Ink.latent
        case .erase:   return Ink.alarm
        }
    }
}

// MARK: - Record row

struct RecordRow: View {
    @ObservedObject var game: RegistryGame
    let record: Record

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(record.code)
                    .font(Face.mono(12, weight: .medium))
                    .foregroundStyle(record.returned ? Ink.alarm : Ink.accent)
                Text("· \(record.year)")
                    .font(Face.label(10))
                    .foregroundStyle(Ink.dim)
                Spacer()
                Text(record.returned ? "RETURNED" : "SEV \(record.severity)")
                    .font(Face.label(10))
                    .tracking(1.2)
                    .foregroundStyle(record.severity == 3 ? Ink.alarm : Ink.dim)
            }

            Text(record.title)
                .font(Face.mono(13))
                .foregroundStyle(Ink.body)
                .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: 8) {
                ForEach(Disposition.allCases) { disposition in
                    DispositionButton(
                        game: game,
                        record: record,
                        disposition: disposition
                    )
                }
            }
        }
        .padding(12)
        .background(Ink.panel)
        .overlay(RoundedRectangle(cornerRadius: 2).stroke(Ink.rule, lineWidth: 1))
    }
}

struct DispositionButton: View {
    @ObservedObject var game: RegistryGame
    let record: Record
    let disposition: Disposition

    var body: some View {
        let enabled = game.canFile(record, as: disposition)
        Button(action: { game.file(record, as: disposition) }) {
            VStack(spacing: 3) {
                Text(disposition.title)
                    .font(Face.label(10))
                    .tracking(1.0)
                    .foregroundStyle(enabled ? tint : Ink.dim)
                Text(effect)
                    .font(Face.label(9))
                    .foregroundStyle(enabled ? Ink.dim : Ink.dim.opacity(0.5))
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
            .background(enabled ? tint.opacity(0.10) : Ink.panelLift.opacity(0.4))
            .overlay(RoundedRectangle(cornerRadius: 2).stroke(enabled ? tint.opacity(0.45) : Ink.rule, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
    }

    private var effect: String {
        switch disposition {
        case .archive: return "+\(record.payout(for: .archive))"
        case .seal:    return "+\(record.payout(for: .seal)) & LEAK"
        case .erase:   return "+\(record.pollution(for: .erase)) POLL"
        }
    }

    private var tint: Color {
        switch disposition {
        case .archive: return Ink.accent
        case .seal:    return Ink.latent
        case .erase:   return Ink.alarm
        }
    }
}

// MARK: - Parts

struct StatCell: View {
    let label: String
    let value: String
    let tint: Color
    let fraction: CGFloat

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label)
                .font(Face.label(10))
                .tracking(1.4)
                .foregroundStyle(Ink.dim)
            Text(value)
                .font(Face.mono(17, weight: .medium))
                .foregroundStyle(tint)
            Meter(value: Int(max(0, min(1, fraction)) * 100), total: 100, tint: tint, height: 3)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Ink.panel)
        .overlay(RoundedRectangle(cornerRadius: 2).stroke(Ink.rule, lineWidth: 1))
    }
}

struct LedgerButton: View {
    let title: String
    let detail: String
    let enabled: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(Face.label(11))
                    .tracking(1.0)
                    .foregroundStyle(enabled ? Ink.body : Ink.dim)
                Text(detail)
                    .font(Face.label(9))
                    .foregroundStyle(Ink.dim)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 10)
            .padding(.vertical, 9)
            .background(Ink.panel)
            .overlay(RoundedRectangle(cornerRadius: 2).stroke(enabled ? Ink.rule : Ink.rule.opacity(0.5), lineWidth: 1))
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
    }
}

// MARK: - Day report

struct DayReportOverlay: View {
    @ObservedObject var game: RegistryGame
    let report: DayReport

    var body: some View {
        ZStack {
            Ink.ground.opacity(0.94).ignoresSafeArea()
            VStack(alignment: .leading, spacing: 14) {
                Text("DAY \(String(format: "%02d", report.day)) CLOSED")
                    .font(Face.mono(16, weight: .semibold))
                    .tracking(2)
                    .foregroundStyle(Ink.body)
                Text("THE LEDGER RECONCILES. TOMORROW'S INTAKE IS ALREADY PRINTING.")
                    .font(Face.label(10))
                    .foregroundStyle(Ink.dim)
                SheetRule()

                row("ARCHIVED", "\(report.archived)", Ink.accent)
                row("SEALED", "\(report.sealed)", Ink.latent)
                row("ERASED", "\(report.erased)", Ink.alarm)
                SheetRule()
                row("BOUNTY BOOKED", "+\(report.revenue)", Ink.accent)
                row("PAYROLL PAID", "-\(report.payroll)", Ink.dim)
                if report.rot > 0 {
                    row("BACKLOG ROT", "+\(report.rot) POLLUTION", Ink.alarm)
                }
                if report.returned > 0 {
                    row("SEALED RETURNED", "\(report.returned)", Ink.alarm)
                }
                SheetRule()
                row("BUDGET", "\(report.budgetAfter)", report.budgetAfter < 8 ? Ink.alarm : Ink.body)
                row("POLLUTION", "\(report.pollutionAfter)", report.pollutionAfter > 60 ? Ink.alarm : Ink.ok)

                InstrumentButton(title: report.rot > 0 ? "OPEN DAY \(min(game.day, RegistryRules.runDays)) · BACKLOG CARRIES" : "OPEN DAY \(min(game.day, RegistryRules.runDays))") {
                    game.dismissReport()
                }
                .padding(.top, 6)
            }
            .padding(22)
            .background(Ink.panel)
            .overlay(RoundedRectangle(cornerRadius: 2).stroke(Ink.rule, lineWidth: 1))
            .padding(22)
            .frame(maxWidth: 520)
        }
    }

    private func row(_ title: String, _ value: String, _ tint: Color) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .font(Face.label(11))
                .tracking(1.2)
                .foregroundStyle(Ink.dim)
            Spacer()
            Text(value)
                .font(Face.mono(13, weight: .medium))
                .foregroundStyle(tint)
        }
    }
}

// MARK: - Ending

struct EndOverlay: View {
    @ObservedObject var game: RegistryGame
    var onExit: () -> Void = {}

    var body: some View {
        ZStack {
            Ink.ground.opacity(0.95).ignoresSafeArea()
            VStack(alignment: .leading, spacing: 14) {
                Text(headline)
                    .font(Face.mono(18, weight: .semibold))
                    .tracking(2)
                    .foregroundStyle(headlineTint)
                Text(subline)
                    .font(Face.label(10))
                    .foregroundStyle(Ink.dim)
                SheetRule()
                row("DAYS HELD", "\(min(game.day - 1, RegistryRules.runDays))", Ink.body)
                row("ARCHIVED", "\(game.archivedTotal)", Ink.accent)
                row("ERASED", "\(game.erasedTotal)", Ink.alarm)
                row("BUDGET", "\(game.budget)", game.budget < 0 ? Ink.alarm : Ink.body)
                row("POLLUTION", "\(game.pollution)", game.pollution > 60 ? Ink.alarm : Ink.ok)
                SheetRule()
                HStack(alignment: .firstTextBaseline) {
                    Text("AUDIT SCORE")
                        .font(Face.label(11))
                        .tracking(1.4)
                        .foregroundStyle(Ink.dim)
                    Spacer()
                    Text("\(game.score)")
                        .font(Face.mono(22, weight: .semibold))
                        .foregroundStyle(headlineTint)
                }
                Text(verdict)
                    .font(Face.mono(12))
                    .foregroundStyle(Ink.body)
                    .fixedSize(horizontal: false, vertical: true)

                Button(action: onExit) {
                    Text("BACK TO THE DESK")
                        .font(Face.mono(15, weight: .medium))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 15)
                        .background(Ink.accent.opacity(0.14))
                        .overlay(RoundedRectangle(cornerRadius: 2).stroke(Ink.accent.opacity(0.6), lineWidth: 1))
                        .foregroundStyle(Ink.accent)
                }
                .buttonStyle(.plain)
                .padding(.top, 6)
            }
            .padding(22)
            .background(Ink.panel)
            .overlay(RoundedRectangle(cornerRadius: 2).stroke(Ink.rule, lineWidth: 1))
            .padding(22)
            .frame(maxWidth: 520)
        }
    }

    private var headline: String {
        switch game.phase {
        case .passed: return "FINAL AUDIT CERTIFIED"
        case .frozen: return "BUDGET FROZEN"
        case .failed: return "ARCHIVE CONDEMNED"
        default:      return "DAY CLOSED"
        }
    }

    private var headlineTint: Color {
        switch game.phase {
        case .passed: return Ink.ok
        case .frozen: return Ink.alarm
        case .failed: return Ink.alarm
        default:      return Ink.body
        }
    }

    private var subline: String {
        switch game.phase {
        case .passed: return "FOURTEEN DAYS WITHOUT A WRIT."
        case .frozen: return "PAYROLL OUTRAN THE BOUNTY."
        case .failed: return "THE ARCHIVE CANNOT BE CLEANED."
        default: return ""
        }
    }

    private var verdict: String {
        switch game.phase {
        case .passed:
            if game.pollution < 30 { return "A clean archive. The next auditor gets a quiet desk." }
            if game.pollution < 60 { return "Balance held. Some paper burned, nothing that shows." }
            return "You survived, but the archive knows your handwriting."
        case .frozen:
            return "Filing is cheap. Staff is not. Next run, grow the shelf before the clerks."
        case .failed:
            return "Erasing was the fast way out. The pollution was the bill."
        default:
            return ""
        }
    }

    private func row(_ title: String, _ value: String, _ tint: Color) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .font(Face.label(11))
                .tracking(1.2)
                .foregroundStyle(Ink.dim)
            Spacer()
            Text(value)
                .font(Face.mono(13, weight: .medium))
                .foregroundStyle(tint)
        }
    }
}
