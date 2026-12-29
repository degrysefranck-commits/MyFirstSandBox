import Foundation

struct Answer: Codable, Hashable {
    let text: String
    let points: Int
    let aliases: [String]?

    var allForms: [String] {
        [text] + (aliases ?? [])
    }
}

struct Question: Codable, Hashable {
    let text: String
    let answers: [Answer]
}

struct QuestionRound: Codable, Hashable {
    let multiplier: Int
    let questions: [Question]
}

struct QuestionBank: Codable, Hashable {
    let rounds: [QuestionRound]
    let finalQuestions: [Question]

    private enum CodingKeys: String, CodingKey {
        case rounds
        case finalQuestions = "final"
    }

    init(rounds: [QuestionRound], finalQuestions: [Question]) {
        self.rounds = rounds
        self.finalQuestions = finalQuestions
    }
}

struct Team: Hashable {
    var name: String
    var score: Int = 0
}

enum ScoreFormatter {
    private static func makeFormatter() -> NumberFormatter {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.locale = Locale(identifier: "fr_FR")
        formatter.groupingSeparator = " "
        return formatter
    }

    static func string(_ value: Int) -> String {
        makeFormatter().string(from: NSNumber(value: value)) ?? String(value)
    }
}
