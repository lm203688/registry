import SwiftUI

// MARK: - Entry

@main
struct RegistryApp: App {
    @StateObject private var progress = RegistryProgress()

    var body: some Scene {
        WindowGroup {
            DeskRoot()
                .environmentObject(progress)
                .preferredColorScheme(.dark)
                .tint(Ink.accent)
        }
    }
}

// MARK: - Root

struct DeskRoot: View {
    private var route: String? {
        ProcessInfo.processInfo.arguments
            .first { $0.hasPrefix("--screen=") }?
            .replacingOccurrences(of: "--screen=", with: "")
    }

    var body: some View {
        ZStack {
            Ink.ground.ignoresSafeArea()
            if let route {
                PreviewRoute(name: route)
            } else {
                HomeView()
            }
        }
    }
}

struct PreviewRoute: View {
    let name: String

    var body: some View {
        switch name {
        case "desk":
            DeskView(game: RegistryGame.previewDesk()) {}
        case "filed":
            DeskView(game: RegistryGame.previewFiled()) {}
        case "report":
            DeskView(game: RegistryGame.previewReport()) {}
        case "audit":
            DeskView(game: RegistryGame.previewEnd()) {}
        case "frozen":
            DeskView(game: RegistryGame.previewFrozen()) {}
        case "failed":
            DeskView(game: RegistryGame.previewFailed()) {}
        default:
            HomeView()
        }
    }
}

// MARK: - Home

struct HomeView: View {
    @EnvironmentObject private var progress: RegistryProgress
    @State private var session: Session?

    struct Session: Identifiable {
        let id = UUID()
        let game: RegistryGame
    }

    private var dayKey: String { RegistryGame.todayKey() }

    var body: some View {
        GeometryReader { geo in
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 20) {
                    masthead
                    dailyCard
                    runCard
                    dispositionLegend
                    rules
                    footer
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 10)
                .frame(maxWidth: 660, alignment: .leading)
                .frame(maxWidth: .infinity)
                .frame(minHeight: geo.size.height, alignment: .center)
            }
            .background(Ink.ground)
        }
        .fullScreenCover(item: $session) { item in
            DeskView(game: item.game) {
                finish(item.game)
                session = nil
            }
        }
    }

    private func finish(_ game: RegistryGame) {
        guard game.runEnded else { return }
        progress.record(score: game.score, certified: game.phase == .passed)
    }

    // MARK: Masthead

    private var masthead: some View {
        VStack(alignment: .leading, spacing: 6) {
            Caption(text: "COMPILE ERRORS")
            Text("THE REGISTRY")
                .font(Face.mono(34, weight: .bold))
                .foregroundStyle(Ink.body)
            Text("Fourteen days at a desk of broken records. Archive them, seal them, or burn them — and live with the archive afterwards.")
                .font(Face.mono(11))
                .foregroundStyle(Ink.dim)
                .fixedSize(horizontal: false, vertical: true)
            SheetRule().padding(.top, 4)
        }
    }

    // MARK: Daily

    private var dailyCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Caption(text: "DAILY LEDGER")
                Spacer()
                Text(dayKey)
                    .font(Face.label(10))
                    .tracking(1.2)
                    .foregroundStyle(Ink.accent)
            }
            Text("SAME INTAKE FOR EVERYONE")
                .font(Face.mono(17, weight: .semibold))
                .foregroundStyle(Ink.body)
            Text("One seed per date: the same fourteen days of records, in the same order, for every clerk on the desk.")
                .font(Face.mono(10))
                .foregroundStyle(Ink.dim)
                .fixedSize(horizontal: false, vertical: true)

            InstrumentButton(title: "OPEN TODAY'S LEDGER") {
                Tap.settle()
                session = Session(game: RegistryGame(isDaily: true))
            }
            .padding(.top, 2)
        }
        .padding(14)
        .background(Ink.panel)
        .overlay(Rectangle().stroke(Ink.accent.opacity(0.35), lineWidth: 1))
    }

    // MARK: Free run

    private var runCard: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack {
                Caption(text: "DESK RUN")
                Spacer()
                Text("BEST \(progress.bestScore)")
                    .font(Face.label(10))
                    .tracking(1.2)
                    .foregroundStyle(Ink.dim)
            }
            Text("Fourteen days, fresh intake, no one watching the score.")
                .font(Face.mono(11))
                .foregroundStyle(Ink.dim)
            InstrumentButton(title: "START A NEW LEDGER") {
                Tap.settle()
                session = Session(game: RegistryGame(seedKey: "DESK-\(Int.random(in: 1000...9999))", isDaily: false))
            }
            HStack(spacing: 14) {
                Text("RUNS \(progress.runs)")
                Text("CERTIFIED \(progress.certified)")
                Spacer()
            }
            .font(Face.label(9))
            .tracking(1.1)
            .foregroundStyle(Ink.dim)
        }
        .padding(14)
        .background(Ink.panel)
    }

    // MARK: Legend

    private var dispositionLegend: some View {
        VStack(alignment: .leading, spacing: 10) {
            Caption(text: "THE THREE DISPOSITIONS")
            legendRow(glyph: "▤", tint: Ink.accent, name: "ARCHIVE", note: "Full bounty. One shelf slot. Auditors can find it.")
            legendRow(glyph: "◈", tint: Ink.latent, name: "SEAL", note: "Retainer on top, no shelf cost — leaks back in two days, worse.")
            legendRow(glyph: "✕", tint: Ink.alarm, name: "ERASE", note: "Pays nothing, frees the shelf, adds pollution you cannot undo.")
        }
        .padding(14)
        .background(Ink.panel)
    }

    private func legendRow(glyph: String, tint: Color, name: String, note: String) -> some View {
        HStack(spacing: 10) {
            Text(glyph)
                .font(Face.mono(16, weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: 26, alignment: .leading)
            VStack(alignment: .leading, spacing: 2) {
                Text(name)
                    .font(Face.mono(12, weight: .medium))
                    .foregroundStyle(Ink.body)
                Text(note)
                    .font(Face.mono(10))
                    .foregroundStyle(Ink.dim)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
    }

    // MARK: Rules

    private var rules: some View {
        VStack(alignment: .leading, spacing: 8) {
            Caption(text: "HOW A RUN WORKS")
            ruleLine("1", "Bounty per record grows with severity. Archiving pays the printed amount; sealing adds one; erasing pays nothing.")
            ruleLine("2", "Clerks close a fixed number of records per day. Whatever is left on the bench rots the archive overnight.")
            ruleLine("3", "Payroll comes out of the same budget. Forty-one days of goodwill will not pay for a fourth clerk.")
            ruleLine("4", "Fourteen days, then the final audit. Clean archive, buried archive, or a frozen desk.")
        }
        .padding(14)
        .background(Ink.panel)
    }

    private func ruleLine(_ number: String, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Text(number)
                .font(Face.mono(11, weight: .semibold))
                .foregroundStyle(Ink.accent)
                .frame(width: 14, alignment: .leading)
            Text(text)
                .font(Face.mono(10))
                .foregroundStyle(Ink.dim)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
    }

    private var footer: some View {
        VStack(alignment: .leading, spacing: 6) {
            SheetRule()
            Text("OFFLINE · NO ACCOUNT · NO ADS · NO PURCHASES")
                .font(Face.label(9))
                .tracking(1.3)
                .foregroundStyle(Ink.dim)
            Text("A Compile Errors desk game")
                .font(Face.label(9))
                .tracking(1.1)
                .foregroundStyle(Ink.dim.opacity(0.7))
        }
        .padding(.top, 4)
    }
}
