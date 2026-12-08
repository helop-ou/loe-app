import Foundation
import Testing
@testable import Loe

/// The books a tag lists: every edition under a heading of that name, in one
/// language, grouped into works with the most often published first.
struct CatalogueHeadingTests {
    // School stories in Estonian, published three times, twice and once, one edition
    // of them under the subject of the same name, and one with no heading at all. The
    // same story in Russian and English, a novel and a book about schools.
    private static let books = """
        (1, 'b1', 'Kevade', 'Oskar Luts', 1912, 1, 0, NULL, 'est', NULL, NULL),
        (2, 'b2', 'Agu Sihvka annab aru', 'Jaan Rannap', 1982, 1, 0, NULL, 'est', NULL, NULL),
        (3, 'b3', 'Pea suu!', 'Helga Nõu', 1983, 1, 0, NULL, 'est', NULL, NULL),
        (4, 'b4', 'Kevade', 'Oskar Luts', 1965, 1, 0, NULL, 'est', NULL, NULL),
        (5, 'b5', 'Pea suu!', 'Helga Nõu', 2001, 1, 0, NULL, 'est', NULL, NULL),
        (6, 'b6', 'Kevade', 'Oskar Luts', 2006, 1, 0, NULL, 'est', NULL, NULL),
        (7, 'b7', 'Pea suu!', 'Helga Nõu', 2010, 1, 0, NULL, 'est', NULL, NULL),
        (8, 'b8', 'Vesna', 'Oskar Luts', 1958, 1, 0, 'Kevade', 'rus', 'est', NULL),
        (9, 'b9', 'Spring', 'Oskar Luts', 2020, 1, 0, 'Kevade', 'eng', 'est', NULL),
        (10, 'b10', 'Tõde ja õigus', 'A. H. Tammsaare', 1926, 1, 0, NULL, 'est', NULL, NULL),
        (11, 'b11', 'Kool ja kodu', 'Õpetaja', 2015, 0, 0, NULL, 'est', NULL, NULL)
        """

    private static let headings = """
        INSERT INTO heading (id, kind, name) VALUES (1, 2, 'koolijutud'), (2, 1, 'koolijutud'), (3, 2, 'romaanid'), (4, 1, 'koolid');
        INSERT INTO edition_heading VALUES (1, 1), (2, 1), (3, 1), (4, 1), (5, 1), (6, 2), (8, 1), (9, 1), (10, 3), (11, 4);
        """

    private func works(under heading: String, in language: String?, limit: Int = 10) async throws -> [CatalogueWork] {
        let catalogue = try Catalogue(url: CatalogueFixture.make(books: Self.books, headings: Self.headings))
        return try await catalogue.works(underHeading: heading, language: language, limit: limit)
    }

    @Test func aGenreListsTheBooksUnderIt() async throws {
        let works = try await works(under: "koolijutud", in: "est")
        #expect(Set(works.map(\.title)) == ["Kevade", "Pea suu!", "Agu Sihvka annab aru"])
    }

    @Test func aSubjectListsTheBooksUnderIt() async throws {
        #expect(try await works(under: "koolid", in: "est").map(\.title) == ["Kool ja kodu"])
    }

    @Test func aGenreAndASubjectOfOneNameAreOneTag() async throws {
        let kevade = try #require(try await works(under: "koolijutud", in: "est").first { $0.title == "Kevade" })
        #expect(kevade.editions.map(\.year) == [2006, 1965, 1912])
    }

    @Test func otherLanguagesAreLeftOut() async throws {
        #expect(try await works(under: "koolijutud", in: "rus").map(\.title) == ["Vesna"])
        #expect(try await works(under: "koolijutud", in: "est").allSatisfy { $0.language == "est" })
    }

    @Test func noLanguageListsEveryLanguage() async throws {
        let works = try await works(under: "koolijutud", in: nil)
        #expect(Set(works.map(\.title)) == ["Kevade", "Pea suu!", "Agu Sihvka annab aru", "Vesna", "Spring"])
    }

    @Test func theMostOftenPublishedComeFirst() async throws {
        let works = try await works(under: "koolijutud", in: "est")
        #expect(works.map(\.title) == ["Kevade", "Pea suu!", "Agu Sihvka annab aru"])
    }

    @Test func theLimitKeepsTheMostPublished() async throws {
        #expect(try await works(under: "koolijutud", in: "est", limit: 2).map(\.title) == ["Kevade", "Pea suu!"])
    }

    @Test func editionsWithoutTheHeadingAreNotListed() async throws {
        let works = try await works(under: "koolijutud", in: "est")
        // „Pea suu!“ is listed for its editions under the heading, and not the one without it.
        let peaSuu = try #require(works.first { $0.title == "Pea suu!" })
        #expect(peaSuu.editions.map(\.year) == [2001, 1983])
        #expect(!works.contains { $0.title == "Tõde ja õigus" || $0.title == "Kool ja kodu" })
    }
}
