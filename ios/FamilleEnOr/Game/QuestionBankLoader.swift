import Foundation

enum QuestionBankLoader {
    enum LoadError: Error {
        case missingResource
        case invalidData
    }

    static let resourceName = "questions"
    static let fileExtension = "json"

    static func decode(_ data: Data) throws -> QuestionBank {
        do {
            let bank = try JSONDecoder().decode(QuestionBank.self, from: data)
            guard !bank.rounds.isEmpty, !bank.finalQuestions.isEmpty else {
                throw LoadError.invalidData
            }
            return bank
        } catch {
            throw LoadError.invalidData
        }
    }

    static func load(url: URL) throws -> QuestionBank {
        guard let data = try? Data(contentsOf: url) else {
            throw LoadError.missingResource
        }
        return try decode(data)
    }

    static func load(bundle: Bundle = .main) -> QuestionBank? {
        guard let url = bundle.url(forResource: resourceName, withExtension: fileExtension) else {
            return nil
        }
        return try? load(url: url)
    }
}
