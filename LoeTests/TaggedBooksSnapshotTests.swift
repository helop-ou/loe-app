import SwiftUI
import Testing
@testable import Loe

@MainActor
struct TaggedBooksSnapshotTests {
    private static func work(_ id: Int, _ title: String, by author: String, _ years: [Int]) -> CatalogueWork {
        // Records no other test has a picture for.
        let editions = years.enumerated().map { index, year in
            CatalogueEdition(id: id * 10 + index, erbID: "b9200\(id)\(index)01", title: title, authors: author, year: year, language: "est")
        }
        return CatalogueWork(id: CatalogueWork.key(for: editions[0]), editions: editions.reversed())
    }

    // School stories, the most often published first: one on a shelf with the
    // reader's own photo, and others that show their cards.
    @Test(arguments: Snapshot.Look.all)
    func theBooksUnderATag(look: Snapshot.Look) throws {
        let works = [
            Self.work(1, "Kevade", by: "Oskar Luts", [1912, 1965, 2006]),
            Self.work(2, "Pea suu!", by: "Helga Nõu", [1983, 2001]),
            Self.work(3, "Palun, härra õpetaja!", by: "Frigyes Karinthy", [1980]),
            Self.work(4, "Agu Sihvka annab aru", by: "Jaan Rannap", [2020]),
        ]
        let photo = EPIKTests.picture(
            width: 200, height: 300,
            left: UIColor(red: 0.55, green: 0.24, blue: 0.2, alpha: 1), right: UIColor(red: 0.72, green: 0.36, blue: 0.27, alpha: 1)
        )
        let list = TaggedBooksList(works: works, photos: [works[0].id: photo]) { _ in }
        try Snapshot.verify(list, named: "tagged-books", look: look)
    }
}
