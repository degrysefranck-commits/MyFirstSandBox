import Foundation

enum GameMode: Hashable {
    case round
    case finalFaceOff
}

enum Phase: Hashable {
    case play
    case steal
    case pick
    case awarded
}

enum ProposalKind: Hashable {
    case ok
    case bad
    case dup

    var symbol: String {
        switch self {
        case .ok: return "✓"
        case .bad: return "✗"
        case .dup: return "↺"
        }
    }
}

enum AwardReason: Hashable {
    case steal
    case stealFailed
    case complete
    case revealAll
}

enum BannerTone: Hashable {
    case info
    case danger
}

enum SoundKind: Hashable {
    case correct
    case wrong
    case strike
    case steal
    case win
    case tick
    case theme
}

struct Proposal: Hashable, Identifiable {
    var id = UUID()
    var text: String
    var kind: ProposalKind
}

struct Hint: Hashable {
    var text: String
    var kind: ProposalKind
}

struct Award: Hashable {
    var team: Int?
    var points: Int
    var reason: AwardReason?
    var match: Bool
}

struct Banner: Hashable, Identifiable {
    var id = UUID()
    var text: String
    var tone: BannerTone = .info
}

struct Prompt: Hashable {
    var label: String
    var placeholder: String
    var isEnabled: Bool
}

struct GameEngine {
    static let questionsPerRound = 3
    static let finalQuestionCount = 5
    static let maxStrikes = 3
    static let maxHistory = 30

    struct Snapshot {
        var teams: [Team]
        var mode: GameMode
        var roundIndex: Int
        var questionIndex: Int
        var finalIndex: Int
        var question: Question?
        var revealed: [Bool]
        var pot: Int
        var strikes: Int
        var activeTeam: Int
        var phase: Phase
        var stealTeam: Int?
        var award: Award?
        var finalPicks: [Int?]
        var finalTallies: [Int]
        var proposals: [Proposal]
        var hint: Hint?
    }

    private(set) var teams: [Team]
    private(set) var mode: GameMode = .round
    private(set) var rounds: [QuestionRound] = []
    private(set) var finalQuestions: [Question] = []
    private(set) var roundIndex = 0
    private(set) var questionIndex = 0
    private(set) var finalIndex = 0
    private(set) var question: Question?
    private(set) var revealed: [Bool] = []
    private(set) var pot = 0
    private(set) var strikes = 0
    private(set) var activeTeam = 0
    private(set) var phase: Phase = .play
    private(set) var stealTeam: Int?
    private(set) var award: Award?
    private(set) var finalPicks: [Int?] = []
    private(set) var finalTallies: [Int] = [0, 0]
    private(set) var proposals: [Proposal] = []
    private(set) var hint: Hint?
    private(set) var banner: Banner?
    private(set) var isFinished = false

    private var history: [Snapshot] = []
    private var cues: [SoundKind] = []

    init(bank: QuestionBank, teamNames: [String]) {
        let names = teamNames.count >= 2 ? teamNames : ["Famille 1", "Famille 2"]
        teams = [Team(name: names[0]), Team(name: names[1])]
        rounds = bank.rounds.map { round in
            QuestionRound(
                multiplier: round.multiplier,
                questions: Array(round.questions.shuffled().prefix(Self.questionsPerRound))
            )
        }
        finalQuestions = Array(bank.finalQuestions.shuffled().prefix(Self.finalQuestionCount))
        start()
    }

    /* MARK: - Cycle de jeu */

    mutating func start() {
        mode = .round
        roundIndex = 0
        questionIndex = 0
        finalIndex = 0
        finalPicks = []
        finalTallies = [0, 0]
        isFinished = false
        teams = teams.map { Team(name: $0.name) }
        loadQuestion()
    }

    private mutating func loadQuestion() {
        guard rounds.indices.contains(roundIndex) else { return }
        let round = rounds[roundIndex]
        guard round.questions.indices.contains(questionIndex) else { return }
        question = round.questions[questionIndex]
        revealed = Array(repeating: false, count: question?.answers.count ?? 0)
        pot = 0
        strikes = 0
        stealTeam = nil
        award = nil
        history.removeAll()
        activeTeam = (roundIndex * Self.questionsPerRound + questionIndex) % 2
        phase = .play
        proposals = []
        hint = nil
    }

    private mutating func startFinal() {
        mode = .finalFaceOff
        finalIndex = 0
        finalPicks = []
        finalTallies = [0, 0]
        history.removeAll()
        loadFinalQuestion()
        banner = Banner(text: "Face à face final : réponses identiques, points doublés !")
    }

    private mutating func loadFinalQuestion() {
        guard finalQuestions.indices.contains(finalIndex) else { return }
        question = finalQuestions[finalIndex]
        revealed = Array(repeating: false, count: question?.answers.count ?? 0)
        pot = 0
        strikes = 0
        stealTeam = nil
        award = nil
        history.removeAll()
        phase = .pick
        finalPicks = []
        proposals = []
        hint = nil
    }

    var multiplier: Int {
        rounds.indices.contains(roundIndex) ? rounds[roundIndex].multiplier : 1
    }

    /* MARK: - Historique */

    private mutating func pushHistory() {
        history.append(
            Snapshot(
                teams: teams,
                mode: mode,
                roundIndex: roundIndex,
                questionIndex: questionIndex,
                finalIndex: finalIndex,
                question: question,
                revealed: revealed,
                pot: pot,
                strikes: strikes,
                activeTeam: activeTeam,
                phase: phase,
                stealTeam: stealTeam,
                award: award,
                finalPicks: finalPicks,
                finalTallies: finalTallies,
                proposals: proposals,
                hint: hint
            )
        )
        if history.count > Self.maxHistory {
            history.removeFirst()
        }
    }

    var canUndo: Bool {
        !history.isEmpty
    }

    mutating func undo() {
        guard let previous = history.popLast() else { return }
        teams = previous.teams
        mode = previous.mode
        roundIndex = previous.roundIndex
        questionIndex = previous.questionIndex
        finalIndex = previous.finalIndex
        question = previous.question
        revealed = previous.revealed
        pot = previous.pot
        strikes = previous.strikes
        activeTeam = previous.activeTeam
        phase = previous.phase
        stealTeam = previous.stealTeam
        award = previous.award
        finalPicks = previous.finalPicks
        finalTallies = previous.finalTallies
        proposals = previous.proposals
        hint = previous.hint
        banner = nil
        cues.append(.tick)
    }

    /* MARK: - Propositions */

    var canPropose: Bool {
        guard question != nil else { return false }
        if mode == .finalFaceOff {
            return phase == .pick && finalPicks.count < 2
        }
        return phase != .awarded
    }

    mutating func submit(_ raw: String) {
        guard canPropose else { return }
        let text = raw.split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
        guard !text.isEmpty else { return }

        let repeated = proposals.contains {
            $0.kind == .bad && AnswerMatcher.normalize($0.text) == AnswerMatcher.normalize(text)
        }
        if repeated {
            hint = Hint(text: "« \(text) » a déjà été proposée.", kind: .dup)
            cues.append(.tick)
            return
        }

        guard let question else { return }
        let index = AnswerMatcher.findAnswer(in: question, proposal: text)

        if mode == .finalFaceOff {
            guard finalPicks.count < 2 else { return }
            let team = teams[finalPicks.count]
            let isLast = finalPicks.count == 1
            pushHistory()
            proposals.append(
                Proposal(
                    text: "Réponse de \(team.name)" + (index == nil ? " (hors tableau)" : ""),
                    kind: index == nil ? .bad : .ok
                )
            )
            hint = isLast
                ? Hint(text: "Question terminée : comparez les réponses.", kind: .dup)
                : Hint(text: "Réponse enregistrée pour \(team.name). On garde le secret !", kind: .dup)
            applyFinalPick(index)
            return
        }

        pushHistory()
        if let index, revealed.indices.contains(index), revealed[index] {
            proposals.append(Proposal(text: text, kind: .dup))
            hint = Hint(text: "« \(question.answers[index].text) » a déjà été trouvée.", kind: .dup)
            cues.append(.tick)
        } else if let index, question.answers.indices.contains(index) {
            proposals.append(Proposal(text: text, kind: .ok))
            hint = Hint(
                text: "Bonne réponse : \(question.answers[index].text) (+\(question.answers[index].points))",
                kind: .ok
            )
            applyReveal(index)
        } else {
            proposals.append(Proposal(text: text, kind: .bad))
            hint = Hint(text: "« \(text) » n'est pas sur le tableau : erreur.", kind: .bad)
            applyStrike()
        }
    }

    /* MARK: - Révélation manuelle */

    mutating func revealAnswer(at index: Int) {
        guard let question, question.answers.indices.contains(index) else { return }
        if mode == .finalFaceOff {
            pickFinalAnswer(at: index)
            return
        }
        if phase == .awarded || (revealed.indices.contains(index) && revealed[index]) {
            return
        }
        pushHistory()
        applyReveal(index)
    }

    private mutating func applyReveal(_ index: Int) {
        guard let question, question.answers.indices.contains(index) else { return }
        revealed[index] = true
        pot += question.answers[index].points
        cues.append(.correct)

        if phase == .steal {
            awardPot(to: activeTeam, reason: .steal)
        } else if revealed.allSatisfy({ $0 }) {
            awardPot(to: activeTeam, reason: .complete)
        }
    }

    /* MARK: - Erreurs et vol */

    mutating func addStrike() {
        if mode == .finalFaceOff || phase == .awarded { return }
        pushHistory()
        applyStrike()
    }

    private mutating func applyStrike() {
        if phase == .steal {
            let defender = 1 - (stealTeam ?? 0)
            cues.append(.wrong)
            awardPot(to: defender, reason: .stealFailed)
            return
        }

        strikes = min(Self.maxStrikes, strikes + 1)
        cues.append(strikes >= Self.maxStrikes ? .strike : .wrong)

        if strikes >= Self.maxStrikes {
            let thief = 1 - activeTeam
            stealTeam = thief
            activeTeam = thief
            phase = .steal
            banner = Banner(
                text: "\(teams[thief].name) peut voler la banque : une seule réponse !",
                tone: .danger
            )
        }
    }

    mutating func switchTeam() {
        if mode == .finalFaceOff || phase != .play { return }
        pushHistory()
        activeTeam = 1 - activeTeam
        hint = nil
        cues.append(.tick)
        banner = Banner(text: "\(teams[activeTeam].name) prend le tableau.")
    }

    mutating func revealAll() {
        guard let question, mode == .round, phase != .awarded else { return }
        pushHistory()
        revealed = Array(repeating: true, count: question.answers.count)
        pot = question.answers.reduce(0) { $0 + $1.points }
        awardPot(to: activeTeam, reason: .revealAll)
    }

    private mutating func awardPot(to teamIndex: Int, reason: AwardReason) {
        let points = mode == .finalFaceOff ? pot : pot * multiplier
        teams[teamIndex].score += points
        phase = .awarded
        award = Award(team: teamIndex, points: points, reason: reason, match: false)

        let name = teams[teamIndex].name
        if points == 0 {
            banner = Banner(text: "Aucune réponse trouvée : la banque reste vide.", tone: .danger)
            return
        }
        switch reason {
        case .steal:
            banner = Banner(text: "Vol réussi par \(name) : +\(ScoreFormatter.string(points)) points !")
        case .stealFailed:
            banner = Banner(text: "Vol raté ! \(name) garde la banque : +\(ScoreFormatter.string(points)) points.")
        case .complete:
            banner = Banner(text: "Banque remplie ! \(name) empoche \(ScoreFormatter.string(points)) points.")
        case .revealAll:
            banner = Banner(text: "\(name) remporte la banque : +\(ScoreFormatter.string(points)) points.")
        }
        cues.append(reason == .stealFailed ? .wrong : .steal)
    }

    /* MARK: - Enchaînement */

    mutating func nextStep() {
        guard phase == .awarded else { return }

        if mode == .finalFaceOff {
            if finalIndex + 1 < finalQuestions.count {
                finalIndex += 1
                loadFinalQuestion()
            } else {
                finishGame()
            }
            return
        }

        guard rounds.indices.contains(roundIndex) else { return }
        let round = rounds[roundIndex]
        if questionIndex + 1 < round.questions.count {
            questionIndex += 1
            loadQuestion()
            return
        }
        if roundIndex + 1 < rounds.count {
            roundIndex += 1
            questionIndex = 0
            loadQuestion()
            banner = Banner(
                text: "Manche \(roundIndex + 1) : les points comptent ×\(rounds[roundIndex].multiplier) !"
            )
            return
        }
        startFinal()
    }

    /* MARK: - Face à face final */

    mutating func pickFinalAnswer(at index: Int) {
        guard phase == .pick, finalPicks.count < 2 else { return }
        guard let question, question.answers.indices.contains(index) else { return }
        pushHistory()
        applyFinalPick(index)
    }

    private mutating func applyFinalPick(_ index: Int?) {
        finalPicks.append(index)
        cues.append(.tick)
        if finalPicks.count == 2 {
            resolveFinalQuestion()
        }
    }

    private mutating func resolveFinalQuestion() {
        guard finalPicks.count == 2, let question else { return }
        let answers = question.answers
        let first = finalPicks[0]
        let second = finalPicks[1]
        let pointsA = first.map { answers[$0].points } ?? 0
        let pointsB = second.map { answers[$0].points } ?? 0
        let match = first != nil && first == second
        let gainA = match ? pointsA * 2 : pointsA
        let gainB = match ? pointsB * 2 : pointsB

        finalTallies[0] += gainA
        finalTallies[1] += gainB
        if let first, revealed.indices.contains(first) {
            revealed[first] = true
        }
        if let second, revealed.indices.contains(second) {
            revealed[second] = true
        }
        phase = .awarded
        award = Award(team: nil, points: 0, reason: nil, match: match)

        if match {
            banner = Banner(
                text: "Réponses identiques : \(ScoreFormatter.string(gainA)) et \(ScoreFormatter.string(gainB)) points doublés !"
            )
            cues.append(.steal)
        } else if first == nil || second == nil {
            let pluralA = gainA > 1 ? "s" : ""
            let pluralB = gainB > 1 ? "s" : ""
            banner = Banner(
                text: "Réponse hors tableau : \(ScoreFormatter.string(gainA)) point\(pluralA) contre \(ScoreFormatter.string(gainB)) point\(pluralB).",
                tone: .danger
            )
            cues.append(.wrong)
        } else {
            banner = Banner(
                text: "Réponses différentes : \(ScoreFormatter.string(gainA)) points contre \(ScoreFormatter.string(gainB))."
            )
            cues.append(.correct)
        }
    }

    /* MARK: - Fin de partie */

    private mutating func finishGame() {
        guard !isFinished else { return }
        teams[0].score += finalTallies[0]
        teams[1].score += finalTallies[1]
        isFinished = true
        cues.append(.win)
    }

    var winner: Int? {
        let scores = teams.map(\.score)
        if scores[0] == scores[1] { return nil }
        return scores[0] > scores[1] ? 0 : 1
    }

    var resultsTitle: String {
        guard let winner else { return "Match nul !" }
        return "\(teams[winner].name) l'emporte !"
    }

    var resultsLede: String {
        if winner == nil {
            return "Les deux familles terminent à égalité : la banque n'a pas voulu choisir."
        }
        return "Face à face final : \(finalTallies[0]) points contre \(finalTallies[1])."
    }

    /* MARK: - Sons */

    mutating func drainCues() -> [SoundKind] {
        let pending = cues
        cues.removeAll()
        return pending
    }

    mutating func clearBanner() {
        banner = nil
    }

    /* MARK: - Lecture pour l'interface */

    var answers: [Answer] {
        question?.answers ?? []
    }

    var isFinalFaceOff: Bool {
        mode == .finalFaceOff
    }

    var isSettled: Bool {
        phase == .awarded
    }

    var roundLabel: String {
        if isFinalFaceOff {
            return "Face à face · \(min(finalIndex + 1, finalQuestions.count))/\(finalQuestions.count)"
        }
        return "Manche \(roundIndex + 1) · ×\(multiplier)"
    }

    var questionBadge: String {
        if isFinalFaceOff {
            return "Face à face · question \(min(finalIndex + 1, finalQuestions.count))/\(finalQuestions.count)"
        }
        return "Question \(questionIndex + 1) · Manche \(roundIndex + 1)"
    }

    var nextLabel: String {
        if isFinalFaceOff {
            return finalIndex + 1 < finalQuestions.count ? "Question suivante" : "Voir les résultats"
        }
        guard rounds.indices.contains(roundIndex) else { return "Question suivante" }
        let round = rounds[roundIndex]
        if questionIndex + 1 < round.questions.count { return "Question suivante" }
        if roundIndex + 1 < rounds.count { return "Manche \(roundIndex + 2)" }
        return "Face à face final"
    }

    var strikeButtonTitle: String {
        phase == .steal ? "Vol raté" : "Erreur"
    }

    var canChangeTeam: Bool {
        !isFinalFaceOff && phase == .play
    }

    var canStrike: Bool {
        !isFinalFaceOff && phase != .awarded
    }

    var canRevealAll: Bool {
        !isFinalFaceOff && phase != .awarded
    }

    var prompt: Prompt {
        if isFinalFaceOff {
            if phase == .pick {
                let team = teams[min(finalPicks.count, teams.count - 1)]
                return Prompt(
                    label: "Au tour de \(team.name)",
                    placeholder: "Réponse de \(team.name)…",
                    isEnabled: finalPicks.count < 2
                )
            }
            return Prompt(label: "Question terminée", placeholder: "Réponses enregistrées", isEnabled: false)
        }
        switch phase {
        case .awarded:
            return Prompt(label: "Banque attribuée", placeholder: "Question terminée", isEnabled: false)
        case .steal:
            let thief = stealTeam ?? activeTeam
            return Prompt(
                label: "Vol : \(teams[thief].name) — une seule réponse",
                placeholder: "Saisissez la réponse…",
                isEnabled: true
            )
        case .play, .pick:
            return Prompt(
                label: "À vous, \(teams[activeTeam].name)",
                placeholder: "Saisissez la réponse…",
                isEnabled: true
            )
        }
    }

    var hintText: String {
        hint?.text ?? "Tapez la réponse, puis validez."
    }

    func turnLabel(for index: Int) -> String {
        if isFinalFaceOff {
            if phase == .pick {
                if finalPicks.isEmpty { return index == 0 ? "À toi de répondre" : "En attente" }
                if finalPicks.count == 1 { return index == 1 ? "À toi de répondre" : "A répondu" }
            }
            return "—"
        }
        if phase == .awarded {
            return award?.team == index ? "Banque gagnée" : "—"
        }
        if phase == .steal {
            return index == (stealTeam ?? activeTeam) ? "Vol !" : "Banque en jeu"
        }
        return index == activeTeam ? "Au tableau" : "En attente"
    }

    func bankGain(for index: Int) -> Int? {
        guard !isFinalFaceOff, let award, award.team == index, award.points > 0 else { return nil }
        return award.points
    }

    func isActiveTeam(_ index: Int) -> Bool {
        if isFinalFaceOff {
            return phase == .pick && finalPicks.count == index
        }
        return index == activeTeam && phase != .awarded
    }

    func isStealing(_ index: Int) -> Bool {
        phase == .steal && index == (stealTeam ?? activeTeam)
    }

    func canTapAnswer(_ index: Int) -> Bool {
        guard let question, question.answers.indices.contains(index) else { return false }
        if isFinalFaceOff {
            return phase == .pick && finalPicks.count < 2
        }
        return phase != .awarded && !(revealed.indices.contains(index) && revealed[index])
    }

    func pickBadge(for index: Int) -> String? {
        guard isFinalFaceOff else { return nil }
        if finalPicks.count > 0, finalPicks[0] == index {
            return teams[0].name
        }
        if finalPicks.count > 1, finalPicks[1] == index {
            return teams[1].name
        }
        return nil
    }

    static func mask(_ text: String) -> String {
        let length = min(14, max(6, text.count))
        return String(repeating: "•", count: length)
    }
}
