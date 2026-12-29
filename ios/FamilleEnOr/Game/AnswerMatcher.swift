import Foundation

enum AnswerMatcher {
    static let threshold = 0.78

    private static let stopwords: Set<String> = [
        "le", "la", "les", "l", "un", "une", "des", "du", "de", "d", "au", "aux", "a",
        "et", "ou", "en", "dans", "sur", "sous", "pour", "par", "avec", "sans",
        "son", "sa", "ses", "mon", "ma", "mes", "ton", "ta", "tes", "notre", "nos",
        "votre", "vos", "leur", "leurs", "ce", "cet", "cette", "ces",
        "il", "elle", "ils", "elles", "on", "nous", "vous", "je", "tu", "se", "s",
        "que", "qui", "quoi", "ne", "pas", "plus", "tres", "tout", "tous",
        "toute", "toutes", "comme", "chez", "y", "est", "sont", "etre", "avoir", "c", "j", "qu"
    ]

    static func normalize(_ value: String) -> String {
        var prepared = value.lowercased()
        prepared = prepared.replacingOccurrences(of: "œ", with: "oe")
        prepared = prepared.replacingOccurrences(of: "æ", with: "ae")

        var stripped = ""
        for scalar in prepared.decomposedStringWithCanonicalMapping.unicodeScalars {
            if (0x0300...0x036F).contains(scalar.value) { continue }
            stripped.unicodeScalars.append(scalar)
        }

        var cleaned = ""
        for scalar in stripped.unicodeScalars {
            switch scalar {
            case "a"..."z", "0"..."9":
                cleaned.unicodeScalars.append(scalar)
            default:
                cleaned.append(" ")
            }
        }
        return cleaned.split(separator: " ").joined(separator: " ")
    }

    static func keywords(_ normalized: String) -> [String] {
        normalized.split(separator: " ")
            .map(String.init)
            .filter { $0.count > 1 && !stopwords.contains($0) }
    }

    static func levenshtein(_ left: String, _ right: String) -> Int {
        if left == right { return 0 }
        let leftChars = Array(left)
        let rightChars = Array(right)
        if leftChars.isEmpty { return rightChars.count }
        if rightChars.isEmpty { return leftChars.count }

        var previous = Array(0...rightChars.count)
        var current = [Int](repeating: 0, count: rightChars.count + 1)

        for i in 1...leftChars.count {
            current[0] = i
            for j in 1...rightChars.count {
                let cost = leftChars[i - 1] == rightChars[j - 1] ? 0 : 1
                current[j] = min(previous[j] + 1, current[j - 1] + 1, previous[j - 1] + cost)
            }
            let swap = previous
            previous = current
            current = swap
        }
        return previous[rightChars.count]
    }

    static func wordClose(_ left: String, _ right: String) -> Double {
        let longest = Double(max(1, max(left.count, right.count)))
        return 1 - Double(levenshtein(left, right)) / longest
    }

    static func similarity(_ proposal: String, _ answer: String) -> Double {
        let left = normalize(proposal)
        let right = normalize(answer)
        if left.isEmpty || right.isEmpty { return 0 }
        if left == right { return 1 }

        let leftWords = keywords(left)
        let rightWords = keywords(right)
        if leftWords.isEmpty || rightWords.isEmpty {
            return wordClose(left, right)
        }

        let leftSet = Set(leftWords)
        let rightSet = Set(rightWords)
        if leftWords.allSatisfy({ rightSet.contains($0) }) ||
            rightWords.allSatisfy({ leftSet.contains($0) }) {
            return 1
        }

        let covered = leftWords.allSatisfy { word in
            rightWords.contains { wordClose(word, $0) >= 0.82 }
        }
        if covered { return 1 }

        let shared = leftWords.filter { rightSet.contains($0) }.count
        let union = Set(leftWords + rightWords).count
        let jaccard = Double(shared) / Double(union)
        let close = wordClose(leftWords.joined(separator: " "), rightWords.joined(separator: " "))
        return max(jaccard, close)
    }

    static func score(_ proposal: String, for answer: Answer) -> Double {
        answer.allForms.reduce(0) { best, form in
            max(best, similarity(proposal, form))
        }
    }

    static func findAnswer(in question: Question, proposal: String) -> Int? {
        var bestIndex: Int?
        var bestScore = 0.0
        for (index, answer) in question.answers.enumerated() {
            let value = score(proposal, for: answer)
            if value >= threshold && value > bestScore {
                bestScore = value
                bestIndex = index
            }
        }
        return bestIndex
    }
}
