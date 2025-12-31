import Foundation

struct VocabularyEntry: Codable, Identifiable, Equatable {
    let id: UUID
    var inputWord: String
    var replacement: String?
    var isEnabled: Bool

    var isReplacementEntry: Bool {
        guard let replacement = replacement else { return false }
        return !replacement.isEmpty
    }

    init(id: UUID = UUID(), inputWord: String, replacement: String? = nil, isEnabled: Bool = true) {
        self.id = id
        self.inputWord = inputWord
        self.replacement = replacement
        self.isEnabled = isEnabled
    }
}
