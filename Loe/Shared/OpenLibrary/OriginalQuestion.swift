import Foundation

/// What Open Library is asked to find the book a translation was made from: the
/// original's title and the translation's lead author. It is asked only when the
/// reader taps the original's title. See docs/catalogue.md, "Books from abroad".
nonisolated struct OriginalQuestion: Hashable, Sendable {
    let title: String
    let leadAuthor: String

    /// Nil for a book that names no original, and for one with no author: a title
    /// alone would match unrelated books.
    init?(of edition: CatalogueEdition) {
        guard let title = edition.originalTitle?.trimmingCharacters(in: .whitespacesAndNewlines), !title.isEmpty,
              let author = edition.leadAuthor?.trimmingCharacters(in: .whitespacesAndNewlines), !author.isEmpty
        else { return nil }
        self.title = title
        leadAuthor = author
    }

    /// The search text, which reads like one a reader would type.
    var text: String { "\(title) \(leadAuthor)" }
}
