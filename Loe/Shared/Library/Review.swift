import Foundation
import SwiftData

/// What the reader thought of a book: answers to a few questions and their own
/// words. A record of its own with no relationship to the book, so it can be
/// shared or published on its own later. Every property has a default, as
/// CloudKit sync requires. See docs/library.md, "Reviews".
@Model
final class Review {
    /// The same on every device, so a copy shared or published later can be found again.
    var reviewID: String = ""
    /// The book, by the keys the shelves find it by, copied when the review is
    /// written and never rewritten.
    var workKey: String = ""
    var erbID: String = ""
    var openLibraryKey: String?
    /// The answers as JSON, by question and choice ID. Read `answers`.
    var answersJSON: String = ""
    var text: String?
    var writtenAt: Date = Date.now
    var editedAt: Date = Date.now

    init(about book: ShelvedBook, answers: ReviewAnswers, text: String, now: Date = .now) {
        reviewID = UUID().uuidString
        workKey = book.workKey
        erbID = book.erbID
        openLibraryKey = book.openLibraryRecord?.workKey
        answersJSON = answers.json
        self.text = Self.clean(text)
        writtenAt = now
        editedAt = now
    }

    var answers: ReviewAnswers {
        ReviewAnswers(json: answersJSON)
    }

    func update(answers: ReviewAnswers, text: String, now: Date = .now) {
        answersJSON = answers.json
        self.text = Self.clean(text)
        editedAt = now
    }

    /// Whether the book is the one this review is about: they share a catalogue
    /// record, an Open Library work or a work key, as two records of one book do.
    func isAbout(_ book: ShelvedBook) -> Bool {
        workKey == book.workKey
            || (!erbID.isEmpty && erbID == book.erbID)
            || (openLibraryKey != nil && openLibraryKey == book.openLibraryRecord?.workKey)
    }

    /// The reader's words with the blank lines and spaces around them gone, and
    /// nothing when nothing is left.
    static func clean(_ text: String) -> String? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    /// Whether a review with these answers and words would say nothing.
    static func isEmpty(answers: ReviewAnswers, text: String) -> Bool {
        answers.isEmpty && clean(text) == nil
    }
}

extension Review {
    /// The book's reviews, the one edited last first. Two devices that each wrote
    /// one while apart leave two.
    static func of(_ book: ShelvedBook, among reviews: [Review]) -> [Review] {
        reviews.filter { $0.isAbout(book) }.sorted { $0.editedAt > $1.editedAt }
    }

    /// The review a book's page shows and edits.
    static func latest(of book: ShelvedBook, among reviews: [Review]) -> Review? {
        of(book, among: reviews).first
    }

    @discardableResult
    static func write(about book: ShelvedBook, answers: ReviewAnswers, text: String, in context: ModelContext, now: Date = .now) -> Review {
        let review = Review(about: book, answers: answers, text: text, now: now)
        context.insert(review)
        return review
    }

    /// Deletes every review of the book, so one from another device does not
    /// take the place of the one the reader deleted.
    static func delete(of book: ShelvedBook, in context: ModelContext) throws {
        for review in of(book, among: try context.fetch(FetchDescriptor<Review>())) {
            context.delete(review)
        }
    }
}

extension ShelvedBook {
    /// Whether removing the book loses something the reader put there, a review
    /// of it included.
    func keepsSomethingOfTheReaders(among reviews: [Review]) -> Bool {
        keepsSomethingOfTheReaders || reviews.contains { $0.isAbout(self) }
    }

    /// Takes the book off the shelves with what the reader wrote about it.
    static func remove(_ book: ShelvedBook, in context: ModelContext) throws {
        try Review.delete(of: book, in: context)
        context.delete(book)
    }
}
