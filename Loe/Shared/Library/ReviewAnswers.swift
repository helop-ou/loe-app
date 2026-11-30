import Foundation

/// The questions a review asks, all of them optional. Their IDs are stored, so
/// never change one. Reword or translate the question instead.
nonisolated enum ReviewQuestion: String, CaseIterable, Sendable {
    case feeling
    case ending
    case recommend

    var prompt: LocalizedStringResource {
        switch self {
        case .feeling: "What was it like?"
        case .ending: "Did the ending surprise you?"
        case .recommend: "Would you recommend it?"
        }
    }

    var choices: [ReviewChoice] {
        switch self {
        case .feeling: [.moving, .gripping, .funny, .thoughtProvoking, .sombre, .cosy]
        case .ending: [.yes, .aLittle, .no]
        case .recommend: [.yes, .maybe, .no]
        }
    }

    /// A book can be several things at once. The other questions take one answer.
    var takesMany: Bool { self == .feeling }
}

/// An answer to a question. Its ID is stored, so never change one.
nonisolated enum ReviewChoice: String, CaseIterable, Sendable {
    case moving
    case gripping
    case funny
    case thoughtProvoking
    case sombre
    case cosy
    case yes
    case aLittle
    case no
    case maybe

    var name: LocalizedStringResource {
        switch self {
        case .moving: "Moving"
        case .gripping: "Gripping"
        case .funny: "Funny"
        case .thoughtProvoking: "Thought-provoking"
        case .sombre: "Sombre"
        case .cosy: "Cosy"
        case .yes: "Yes"
        case .aLittle: "A little"
        case .no: "No"
        case .maybe: "Maybe"
        }
    }
}

/// The reader's answers, kept by question and choice ID, never by the words
/// shown, so a question can be reworded or translated and its answers stay.
/// Questions and choices this version does not know are kept as they are.
nonisolated struct ReviewAnswers: Equatable, Sendable {
    private var picks: [String: [String]]

    init() {
        picks = [:]
    }

    /// Answers that can't be read count as none, rather than losing the review.
    init(json: String) {
        let decoded = try? JSONDecoder().decode([String: [String]].self, from: Data(json.utf8))
        picks = (decoded ?? [:]).filter { !$0.value.isEmpty }
    }

    var json: String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        let data = (try? encoder.encode(picks)) ?? Data("{}".utf8)
        return String(decoding: data, as: UTF8.self)
    }

    var isEmpty: Bool { picks.isEmpty }

    /// The choices picked for a question, in the order the question offers them.
    func chosen(for question: ReviewQuestion) -> [ReviewChoice] {
        let ids = picks[question.rawValue] ?? []
        return question.choices.filter { ids.contains($0.rawValue) }
    }

    func isChosen(_ choice: ReviewChoice, for question: ReviewQuestion) -> Bool {
        picks[question.rawValue]?.contains(choice.rawValue) ?? false
    }

    /// Picks a choice, or takes it back when it was picked. A question that takes
    /// one answer gives up the one it had.
    mutating func toggle(_ choice: ReviewChoice, for question: ReviewQuestion) {
        guard question.choices.contains(choice) else { return }
        var ids = picks[question.rawValue] ?? []
        if ids.contains(choice.rawValue) {
            ids.removeAll { $0 == choice.rawValue }
        } else if question.takesMany {
            ids.append(choice.rawValue)
            ids.sort()
        } else {
            ids = [choice.rawValue]
        }
        picks[question.rawValue] = ids.isEmpty ? nil : ids
    }
}
