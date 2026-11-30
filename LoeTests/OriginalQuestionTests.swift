import Foundation
import Testing
@testable import Loe

/// Finding the book a translation was made from on Open Library.
struct OriginalQuestionTests {
    private static let aveMaria = CatalogueEdition(
        id: 65, erbID: "b54543241", title: "Ave Maria", authors: "Andy Weir", translators: "Tiina Randus",
        language: "est", originalTitle: "Project Hail Mary", originalLanguage: "eng"
    )

    private static let hailMary = OpenLibraryBook(
        record: OpenLibraryRecord(workKey: "/works/OL21745884W"), title: "Project Hail Mary", authors: ["Andy Weir"]
    )

    private static func question(_ title: String?, by authors: String?) -> OriginalQuestion? {
        OriginalQuestion(of: CatalogueEdition(id: 1, erbID: "b1", title: "Tõlge", authors: authors, originalTitle: title))
    }

    @Test func itAsksByTheOriginalsTitleAndTheLeadAuthor() throws {
        let question = try #require(OriginalQuestion(of: Self.aveMaria))
        #expect(question.text == "Project Hail Mary Andy Weir")
        // Only the first of several authors, as the catalogue finds a person's books.
        #expect(Self.question("Good omens", by: "Terry Pratchett; Neil Gaiman")?.text == "Good omens Terry Pratchett")
    }

    /// With no author a title alone would match unrelated books, so nothing is asked.
    @Test func aBookWithNoOriginalOrNoAuthorAsksNothing() {
        #expect(Self.question(nil, by: "Andy Weir") == nil)
        #expect(Self.question("Beowulf", by: nil) == nil)
        #expect(Self.question("  ", by: "Andy Weir") == nil)
        #expect(Self.question("Beowulf", by: " ") == nil)
    }

    @Test func theOriginalIsTheBookWithItsTitleAndAuthor() throws {
        let question = try #require(OriginalQuestion(of: Self.aveMaria))
        #expect(Self.hailMary.asOriginal(question) == Self.hailMary)
        // The catalogue writes a title in lower case and a name without its initial.
        let reach = try #require(Self.question("Halo: the fall of Reach", by: "Eric Nylund"))
        let halo = OpenLibraryBook(record: .init(workKey: "/works/OL1W"), title: "Halo: The Fall of Reach", authors: ["Eric S. Nylund"])
        #expect(halo.asOriginal(reach) == halo)
    }

    @Test func anotherBookOrAnotherAuthorsIsNotTheOriginal() throws {
        let question = try #require(OriginalQuestion(of: Self.aveMaria))
        let martian = OpenLibraryBook(record: .init(workKey: "/works/OL2W"), title: "The Martian", authors: ["Andy Weir"])
        #expect(martian.asOriginal(question) == nil)
        let summary = OpenLibraryBook(record: .init(workKey: "/works/OL3W"), title: "Project Hail Mary", authors: ["Irb Media"])
        #expect(summary.asOriginal(question) == nil)
        let unsigned = OpenLibraryBook(record: .init(workKey: "/works/OL4W"), title: "Project Hail Mary", authors: [])
        #expect(unsigned.asOriginal(question) == nil)
    }

    /// Open Library's saved answer: the work is the Philosopher's Stone, and its
    /// English edition, which Search shows, the Sorcerer's.
    @Test func aWorkShownUnderAnotherTitleIsFoundByItsOwn() throws {
        let saved = URL(filePath: #filePath).deletingLastPathComponent()
            .appending(path: "Fixtures/openlibrary-original-philosophers-stone.json")
        let books = OpenLibraryBook.books(in: try JSONDecoder().decode(OpenLibrarySearchResponse.self, from: Data(contentsOf: saved)))
        #expect(books.first?.title == "Harry Potter and the Sorcerer's Stone")
        let question = try #require(Self.question("Harry Potter and the philosopher's stone", by: "J. K. Rowling"))
        let originals = books.compactMap { $0.asOriginal(question) }
        // Its page then reads as the original does, and it is still the same work.
        #expect(originals.map(\.title) == ["Harry Potter and the Philosopher's Stone"])
        #expect(originals.first?.record == books.first?.record)
        #expect(originals.first?.work.title == "Harry Potter and the Philosopher's Stone")
    }

    @Test func openLibraryIsAskedOnceForAnOriginal() async throws {
        let asked = Asked()
        let answer = #"""
            {"docs": [{"key": "/works/OL36735881W", "title": "The Martian / Artemis / Project Hail Mary", "author_name": ["Andy Weir"]},
             {"key": "/works/OL21745884W", "title": "Project Hail Mary", "author_name": ["Andy Weir"], "first_publish_year": 2021}]}
            """#
        let client = OpenLibrary { request in
            await asked.add(request)
            return Data(answer.utf8)
        }
        let question = try #require(OriginalQuestion(of: Self.aveMaria))
        let book = try await client.book(for: question)
        // The book itself, not the first thing the search answered with.
        #expect(book?.record.workKey == "/works/OL21745884W")
        #expect(book?.year == 2021)
        let url = try #require(await asked.requests.first?.url)
        let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        #expect(url.host() == "openlibrary.org")
        #expect(url.path() == "/search.json")
        #expect(items.first { $0.name == "q" }?.value == "Project Hail Mary Andy Weir")
        // A second tap is answered from memory.
        #expect(try await client.book(for: question) == book)
        #expect(await asked.requests.count == 1)
    }

    @Test func anOriginalOpenLibraryLacksIsNoBook() async throws {
        let client = OpenLibrary { _ in
            Data(#"{"docs": [{"key": "/works/OL1W", "title": "Artemis", "author_name": ["Andy Weir"]}]}"#.utf8)
        }
        let question = try #require(OriginalQuestion(of: Self.aveMaria))
        #expect(try await client.book(for: question) == nil)
    }

    /// A failure is not kept, so the next tap asks again.
    @Test func aFailedAnswerIsAskedForAgain() async throws {
        let asked = Asked()
        let client = OpenLibrary { request in
            await asked.add(request)
            guard await asked.requests.count > 1 else { throw URLError(.notConnectedToInternet) }
            return Data(#"{"docs": [{"key": "/works/OL21745884W", "title": "Project Hail Mary", "author_name": ["Andy Weir"]}]}"#.utf8)
        }
        let question = try #require(OriginalQuestion(of: Self.aveMaria))
        await #expect(throws: URLError.self) { try await client.book(for: question) }
        #expect(try await client.book(for: question) == Self.hailMary)
    }
}

private actor Asked {
    private(set) var requests: [URLRequest] = []
    func add(_ request: URLRequest) { requests.append(request) }
}
