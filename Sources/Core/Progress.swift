import Foundation

@MainActor
final class RegistryProgress: ObservableObject {
    @Published var bestScore: Int {
        didSet { defaults.set(bestScore, forKey: Keys.best) }
    }
    @Published var runs: Int {
        didSet { defaults.set(runs, forKey: Keys.runs) }
    }
    @Published var certified: Int {
        didSet { defaults.set(certified, forKey: Keys.certified) }
    }

    private let defaults: UserDefaults

    private enum Keys {
        static let best = "rg.best"
        static let runs = "rg.runs"
        static let certified = "rg.certified"
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        self.bestScore = defaults.integer(forKey: Keys.best)
        self.runs = defaults.integer(forKey: Keys.runs)
        self.certified = defaults.integer(forKey: Keys.certified)
    }

    func record(score: Int, certified: Bool) {
        runs += 1
        if score > bestScore { bestScore = score }
        if certified { self.certified += 1 }
    }
}
