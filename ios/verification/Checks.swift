import Foundation

var failures: [String] = []
var checks = 0

func check(_ condition: Bool, _ message: @autoclosure () -> String) {
    checks += 1
    if !condition { failures.append(message()) }
}

func checkEqual<T: Equatable>(_ actual: T, _ expected: T, _ label: @autoclosure () -> String) {
    checks += 1
    if actual != expected {
        failures.append("\(label()): attendu \(expected), obtenu \(actual)")
    }
}

extension SoundKind {
    var rawDescription: String {
        switch self {
        case .correct: return "correct"
        case .wrong: return "wrong"
        case .strike: return "strike"
        case .steal: return "steal"
        case .win: return "win"
        case .tick: return "tick"
        case .theme: return "theme"
        }
    }
}

struct Expected: Decodable {
    let questions: [Question]
    let proposals: [String]
    let picks: [[Int?]]
    let sims: [String: [[[Double]]]]
    let normals: [String]
}

@main
struct Checks {
    static func main() throws {
        let base = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
        let bankURL = base.appendingPathComponent("../FamilleEnOr/Resources/questions.json")
        let expectedURL = base.appendingPathComponent("expected.json")
        let outputDirectory = base.appendingPathComponent(".build")

        let bank = try QuestionBankLoader.load(url: bankURL)
        let expected = try JSONDecoder().decode(Expected.self, from: Data(contentsOf: expectedURL))

        checkEqual(bank.rounds.count, 3, "nombre de manches")
        checkEqual(bank.rounds.map(\.multiplier), [1, 2, 3], "multiplicateurs")
        checkEqual(bank.rounds.map { $0.questions.count }, [5, 5, 5], "questions par manche")
        checkEqual(bank.finalQuestions.count, 5, "questions du face à face")
        for round in bank.rounds {
            for question in round.questions {
                checkEqual(question.answers.reduce(0) { $0 + $1.points }, 100, "total des points")
                check((5...7).contains(question.answers.count), "nombre de réponses entre 5 et 7")
            }
        }
        for question in bank.finalQuestions {
            checkEqual(question.answers.reduce(0) { $0 + $1.points }, 100, "total des points du face à face")
        }
        checkEqual(bank.finalQuestions, expected.questions.suffix(5).map { $0 }, "banque identique au JSON extrait")

        for (index, proposal) in expected.proposals.enumerated() {
            checkEqual(AnswerMatcher.normalize(proposal), expected.normals[index], "normalize « \(proposal) »")
        }

        var pickMismatches = 0
        for (questionIndex, question) in expected.questions.enumerated() {
            for (proposalIndex, proposal) in expected.proposals.enumerated() {
                let swiftPick = AnswerMatcher.findAnswer(in: question, proposal: proposal)
                let referencePick = expected.picks[questionIndex][proposalIndex]
                if swiftPick != referencePick {
                    pickMismatches += 1
                    if pickMismatches <= 10 {
                        failures.append(
                            "findAnswer question \(questionIndex) « \(proposal) » : référence \(String(describing: referencePick)) / Swift \(String(describing: swiftPick))"
                        )
                    }
                }
            }
        }
        checks += 1
        if pickMismatches > 0 {
            failures.append(
                "\(pickMismatches) désaccords de findAnswer sur \(expected.questions.count * expected.proposals.count) comparaisons"
            )
        }

        var simMismatches = 0
        for (key, perAnswer) in expected.sims {
            guard let questionIndex = Int(key) else { continue }
            let question = expected.questions[questionIndex]
            for (answerIndex, perForm) in perAnswer.enumerated() {
                let forms = question.answers[answerIndex].allForms
                for (formIndex, perProposal) in perForm.enumerated() {
                    for (proposalIndex, referenceValue) in perProposal.enumerated() {
                        let swiftValue = AnswerMatcher.similarity(expected.proposals[proposalIndex], forms[formIndex])
                        if abs(swiftValue - referenceValue) > 1e-9 {
                            simMismatches += 1
                            if simMismatches <= 10 {
                                failures.append(
                                    "similarity q\(questionIndex) a\(answerIndex) « \(expected.proposals[proposalIndex]) » vs « \(forms[formIndex]) » : référence \(referenceValue) / Swift \(swiftValue)"
                                )
                            }
                        }
                    }
                }
            }
        }
        checks += 1
        if simMismatches > 0 {
            failures.append("\(simMismatches) écarts de similarité")
        }

        func makeEngine(_ names: [String] = ["Famille A", "Famille B"]) -> GameEngine {
            GameEngine(bank: bank, teamNames: names)
        }

        func answerText(_ engine: GameEngine, _ index: Int) -> String {
            engine.answers[index].text
        }

        var engine = makeEngine()
        checkEqual(engine.teams.map(\.name), ["Famille A", "Famille B"], "noms des équipes")
        checkEqual(engine.rounds.map { $0.questions.count }, [3, 3, 3], "questions tirées par manche")
        checkEqual(engine.finalQuestions.count, 5, "questions tirées pour le face à face")
        checkEqual(engine.mode, GameMode.round, "mode initial")
        checkEqual(engine.phase, Phase.play, "phase initiale")
        checkEqual(engine.activeTeam, 0, "première équipe")
        checkEqual(engine.pot, 0, "banque initiale")
        checkEqual(engine.strikes, 0, "erreurs initiales")
        check(engine.question != nil, "question chargée")
        checkEqual(engine.canUndo, false, "historique vide")

        engine.submit(answerText(engine, 0))
        checkEqual(engine.revealed.first, true, "première réponse révélée")
        checkEqual(engine.pot, engine.answers[0].points, "banque créditée")
        checkEqual(engine.proposals.last?.kind, ProposalKind.ok, "pastille verte")
        checkEqual(engine.phase, Phase.play, "phase toujours en jeu")

        engine.submit(answerText(engine, 0))
        checkEqual(engine.proposals.last?.kind, ProposalKind.dup, "pastille déjà dite")
        checkEqual(engine.strikes, 0, "aucune erreur pour un doublon")

        engine.submit("zzzz")
        checkEqual(engine.strikes, 1, "première erreur")
        engine.submit("zzzz")
        checkEqual(engine.strikes, 1, "proposition répétée non comptée")
        engine.submit("qqqq")
        checkEqual(engine.strikes, 2, "deuxième erreur")
        engine.submit("wwww")
        checkEqual(engine.strikes, 3, "troisième erreur")
        checkEqual(engine.phase, Phase.steal, "phase de vol")
        checkEqual(engine.stealTeam, 1, "équipe adverse en vol")
        checkEqual(engine.activeTeam, 1, "la main passe à l'équipe qui vole")

        let potBeforeSteal = engine.pot
        let lastAnswer = engine.answers.count - 1
        check(engine.revealed[lastAnswer] == false, "dernière réponse encore cachée")
        engine.submit(answerText(engine, lastAnswer))
        checkEqual(engine.phase, Phase.awarded, "vol réussi : banque attribuée")
        checkEqual(
            engine.teams[1].score,
            (potBeforeSteal + engine.answers[lastAnswer].points) * engine.multiplier,
            "score du vol"
        )
        checkEqual(engine.award?.reason, AwardReason.steal, "raison du gain")
        checkEqual(engine.canPropose, false, "saisie verrouillée après attribution")

        engine.undo()
        checkEqual(engine.teams[1].score, 0, "annulation du vol")
        checkEqual(engine.phase, Phase.steal, "retour en phase de vol")

        engine = makeEngine()
        engine.revealAll()
        checkEqual(engine.phase, Phase.awarded, "tout révélé : question clôturée")
        checkEqual(engine.pot, 100, "banque complète")
        checkEqual(engine.teams[0].score, 100 * engine.multiplier, "points de la manche")
        checkEqual(engine.revealed.allSatisfy { $0 }, true, "toutes les réponses visibles")

        engine = makeEngine()
        let firstAnswerPoints = engine.answers[0].points
        engine.revealAnswer(at: 0)
        checkEqual(engine.pot, firstAnswerPoints, "révélation manuelle")
        engine.addStrike()
        checkEqual(engine.strikes, 1, "erreur manuelle")
        engine.undo()
        checkEqual(engine.strikes, 0, "erreur annulée")
        engine.undo()
        checkEqual(engine.pot, 0, "révélation annulée")
        engine.undo()
        checkEqual(engine.pot, 0, "annulation impossible sans historique")

        engine = makeEngine()
        engine.revealAll()
        engine.nextStep()
        checkEqual(engine.questionIndex, 1, "question suivante")
        checkEqual(engine.activeTeam, 1, "le tableau alterne")
        engine.revealAll()
        engine.nextStep()
        checkEqual(engine.questionIndex, 2, "troisième question")
        checkEqual(engine.activeTeam, 0, "le tableau alterne encore")
        engine.revealAll()
        checkEqual(engine.teams.reduce(0) { $0 + $1.score }, 300, "trois banques à ×1")
        engine.nextStep()
        checkEqual(engine.roundIndex, 1, "manche 2")
        checkEqual(engine.questionIndex, 0, "première question de la manche 2")
        checkEqual(engine.multiplier, 2, "multiplicateur ×2")
        checkEqual(engine.activeTeam, 1, "alternance entre manches")

        for _ in 0..<3 {
            engine.revealAll()
            engine.nextStep()
        }
        checkEqual(engine.roundIndex, 2, "manche 3")
        checkEqual(engine.multiplier, 3, "multiplicateur ×3")
        for _ in 0..<3 {
            engine.revealAll()
            engine.nextStep()
        }
        checkEqual(engine.mode, GameMode.finalFaceOff, "passage au face à face")
        checkEqual(engine.phase, Phase.pick, "phase de choix")
        checkEqual(engine.finalPicks.count, 0, "aucune réponse enregistrée")

        let doubled = engine.answers[0].points * 2
        engine.submit(engine.answers[0].text)
        checkEqual(engine.finalPicks.count, 1, "première réponse du face à face")
        engine.submit(engine.answers[0].text)
        checkEqual(engine.finalPicks.count, 2, "deuxième réponse du face à face")
        checkEqual(engine.phase, Phase.awarded, "question du face à face résolue")
        checkEqual(engine.finalTallies, [doubled, doubled], "réponses identiques : points doublés")
        checkEqual(engine.award?.match, true, "égalité des réponses signalée")

        engine.nextStep()
        checkEqual(engine.finalIndex, 1, "question suivante du face à face")
        let secondFinal = engine.answers
        engine.submit(secondFinal[0].text)
        engine.submit(secondFinal[1].text)
        checkEqual(engine.finalTallies[0], doubled + secondFinal[0].points, "points de la première famille")
        checkEqual(engine.finalTallies[1], doubled + secondFinal[1].points, "points de la seconde famille")

        engine.nextStep()
        engine.submit("hors tableau")
        check(engine.finalPicks.first! == nil, "réponse hors tableau enregistrée comme nulle")
        engine.submit(engine.answers[2].text)
        checkEqual(engine.finalTallies[0], doubled + secondFinal[0].points, "hors tableau : zéro point")
        checkEqual(
            engine.finalTallies[1],
            doubled + secondFinal[1].points + engine.answers[2].points,
            "points de la réponse valide"
        )

        var guardCounter = 0
        while !engine.isFinished && guardCounter < 20 {
            guardCounter += 1
            if engine.phase == .awarded {
                engine.nextStep()
                continue
            }
            engine.submit("hors tableau")
            engine.submit("rien du tout")
        }
        check(engine.isFinished, "partie terminée après les cinq questions")
        checkEqual(engine.phase, Phase.awarded, "dernière question clôturée")
        check(engine.finalTallies[0] + engine.finalTallies[1] > 0, "points du face à face comptés")
        check(engine.resultsTitle.count > 0, "titre des résultats")

        engine = makeEngine(["Solo", ""])
        checkEqual(engine.teams[0].name, "Solo", "nom personnalisé")
        checkEqual(engine.teams[1].name, "", "nom vide conservé")

        engine = makeEngine()
        engine.submit(answerText(engine, 1))
        engine.switchTeam()
        checkEqual(engine.activeTeam, 1, "changement d'équipe")
        checkEqual(engine.turnLabel(for: 0), "En attente", "libellé de l'équipe qui attend")
        checkEqual(engine.turnLabel(for: 1), "Au tableau", "libellé de l'équipe au tableau")
        checkEqual(engine.canChangeTeam, true, "changement possible en jeu")
        engine.revealAll()
        checkEqual(engine.canChangeTeam, false, "changement impossible après attribution")
        checkEqual(engine.award?.team, 1, "la banque va à l'équipe qui jouait")

        checkEqual(GameEngine.mask("Dans le canapé").count, 14, "masque plafonné à 14 points")
        checkEqual(GameEngine.mask("WC").count, 6, "masque plancher à 6 points")
        checkEqual(GameEngine.mask("Dans le canapé").allSatisfy { $0 == "•" }, true, "masque composé de puces")

        engine = makeEngine()
        engine.revealAll()
        checkEqual(engine.bankGain(for: 0), 100 * engine.multiplier, "gain affiché sur la carte d'équipe")
        checkEqual(engine.bankGain(for: 1), nil, "pas de gain pour l'autre équipe")
        checkEqual(engine.prompt.label, "Banque attribuée", "libellé de saisie après attribution")
        checkEqual(engine.prompt.isEnabled, false, "saisie désactivée après attribution")
        checkEqual(engine.strikeButtonTitle, "Erreur", "libellé du bouton erreur")
        checkEqual(engine.nextLabel, "Question suivante", "libellé du bouton suivant")

        engine = makeEngine()
        checkEqual(engine.drainCues().count, 0, "aucun son au chargement")

        engine = makeEngine()
        engine.submit(answerText(engine, 0))
        checkEqual(engine.drainCues().contains(.correct), true, "son de bonne réponse")
        checkEqual(engine.drainCues().count, 0, "sons vidés après lecture")

        var wavSizes: [SoundKind: Int] = [:]
        for kind in [SoundKind.correct, .wrong, .strike, .steal, .win, .tick, .theme] {
            let data = ToneSynth.wav(for: kind.tones)
            wavSizes[kind] = data.count
            check(data.count > 44, "WAV généré pour \(kind.rawDescription)")
            checkEqual(Array(data.prefix(4)), Array("RIFF".utf8), "en-tête RIFF pour \(kind.rawDescription)")
            checkEqual(Array(data[8..<12]), Array("WAVE".utf8), "en-tête WAVE pour \(kind.rawDescription)")
            try data.write(to: outputDirectory.appendingPathComponent("\(kind.rawDescription).wav"))
        }
        check(
            (wavSizes[.theme] ?? 0) > 400_000,
            "générique de plusieurs secondes"
        )

        print("vérifications: \(checks)")
        if failures.isEmpty {
            print("OK — reconnaissance, moteur et sons conformes à la version web")
        } else {
            print("ÉCHECS (\(failures.count)):")
            for failure in failures.prefix(40) {
                print(" - \(failure)")
            }
            exit(1)
        }
    }
}
