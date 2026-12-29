import SwiftUI

@MainActor
final class GameStore: ObservableObject {
    enum Screen: Hashable {
        case home
        case game
        case results
    }

    private enum Keys {
        static let teamNames = "famille-en-or:team-names"
        static let sound = "famille-en-or:sound"
    }

    @Published private(set) var screen: Screen = .home
    @Published private(set) var engine: GameEngine?
    @Published private(set) var isIntroVisible = false
    @Published var proposalText = ""
    @Published var teamAName: String
    @Published var teamBName: String
    @Published var isSoundOn: Bool {
        didSet {
            UserDefaults.standard.set(isSoundOn, forKey: Keys.sound)
            soundPlayer.isMuted = !isSoundOn
        }
    }

    private(set) var bank: QuestionBank
    private let soundPlayer = SoundPlayer()
    private var introTask: Task<Void, Never>?

    init() {
        let names = UserDefaults.standard.stringArray(forKey: Keys.teamNames) ?? []
        teamAName = names.count > 0 ? names[0] : "Famille Martin"
        teamBName = names.count > 1 ? names[1] : "Famille Bernard"
        isSoundOn = UserDefaults.standard.object(forKey: Keys.sound) as? Bool ?? true
        bank = QuestionBankLoader.load() ?? QuestionBank(rounds: [], finalQuestions: [])
        soundPlayer.isMuted = !isSoundOn
    }

    var hasBank: Bool {
        !bank.rounds.isEmpty && !bank.finalQuestions.isEmpty
    }

    /* MARK: - Navigation */

    func startGame() {
        let nameA = cleaned(teamAName, fallback: "Famille 1")
        let nameB = cleaned(teamBName, fallback: "Famille 2")
        teamAName = nameA
        teamBName = nameB
        UserDefaults.standard.set([nameA, nameB], forKey: Keys.teamNames)

        guard hasBank else { return }

        engine = GameEngine(bank: bank, teamNames: [nameA, nameB])
        proposalText = ""
        screen = .game
        if isSoundOn {
            soundPlayer.play(.theme)
        }
        showIntro()
    }

    func goHome() {
        introTask?.cancel()
        introTask = nil
        isIntroVisible = false
        engine = nil
        proposalText = ""
        screen = .home
    }

    func toggleSound() {
        isSoundOn.toggle()
    }

    /* MARK: - Intro */

    private func showIntro() {
        isIntroVisible = true
        introTask?.cancel()
        introTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 4_200_000_000)
            if Task.isCancelled { return }
            self?.dismissIntro()
        }
    }

    func dismissIntro() {
        introTask?.cancel()
        introTask = nil
        withAnimation(.easeOut(duration: 0.35)) {
            isIntroVisible = false
        }
    }

    /* MARK: - Actions de jeu */

    func submitProposal() {
        let text = proposalText
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        proposalText = ""
        apply { $0.submit(text) }
    }

    func revealAnswer(_ index: Int) {
        apply { $0.revealAnswer(at: index) }
    }

    func addStrike() {
        apply { $0.addStrike() }
    }

    func changeTeam() {
        apply { $0.switchTeam() }
    }

    func revealAll() {
        apply { $0.revealAll() }
    }

    func next() {
        apply { $0.nextStep() }
    }

    func undo() {
        apply { $0.undo() }
    }

    func clearBanner() {
        guard var current = engine, current.banner != nil else { return }
        current.clearBanner()
        engine = current
    }

    private func apply(_ action: (inout GameEngine) -> Void) {
        guard var current = engine else { return }
        action(&current)
        let cues = current.drainCues()
        engine = current
        for cue in cues where isSoundOn {
            soundPlayer.play(cue)
        }
        if current.isFinished && screen == .game {
            screen = .results
        }
    }

    private func cleaned(_ value: String, fallback: String) -> String {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? fallback : trimmed
    }
}
