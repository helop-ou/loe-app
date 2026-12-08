import Foundation
import Testing
@testable import Loe

/// The Read shelf by the year each book was finished.
struct ReadByYearTests {
    private static func calendar(in zone: String) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: zone)!
        return calendar
    }

    private static let tallinn = calendar(in: "Europe/Tallinn")

    /// A moment, in Tallinn unless another calendar is given.
    private static func date(_ year: Int, _ month: Int, _ day: Int, at hour: Int = 12, in calendar: Calendar = tallinn) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour))!
    }

    private static func book(_ title: String, finished: Date?, changed: Date = date(2026, 1, 1)) -> ShelvedBook {
        let edition = CatalogueEdition(id: 1, erbID: "", title: title, authors: "Jaan Kross", language: "est")
        let book = ShelvedBook(edition: edition, workKey: CatalogueWork.key(for: edition), shelf: .read, now: changed)
        book.finishedAt = finished
        return book
    }

    private func sections(_ books: [ShelvedBook], calendar: Calendar = ReadByYearTests.tallinn) -> [(year: Int?, titles: [String])] {
        ReadByYear.sections(of: books, calendar: calendar).map { ($0.year, $0.books.map(\.title)) }
    }

    @Test func theNewestYearComesFirst() {
        let books = [
            Self.book("Kevade", finished: Self.date(2024, 5, 1)),
            Self.book("Keisri hull", finished: Self.date(2026, 2, 1)),
            Self.book("Nukitsamees", finished: Self.date(2025, 9, 1)),
        ]
        #expect(sections(books).map(\.year) == [2026, 2025, 2024])
    }

    @Test func theLatestFinishComesFirstWithinAYear() {
        let books = [
            Self.book("Kevade", finished: Self.date(2026, 3, 1)),
            Self.book("Keisri hull", finished: Self.date(2026, 11, 1)),
            Self.book("Nukitsamees", finished: Self.date(2026, 6, 1)),
        ]
        let read = sections(books)
        #expect(read.map(\.year) == [2026])
        #expect(read.first?.titles == ["Keisri hull", "Nukitsamees", "Kevade"])
    }

    /// A day the reader set is kept at noon, so two books finished on one day often
    /// have the same moment.
    @Test func equalFinishesGoByTitle() {
        let noon = Self.date(2026, 6, 1)
        let tammsaare = Self.book("Tõde ja õigus", finished: noon)
        let luts = Self.book("Kevade", finished: noon)
        #expect(sections([tammsaare, luts]).first?.titles == ["Kevade", "Tõde ja õigus"])
        #expect(sections([luts, tammsaare]).first?.titles == ["Kevade", "Tõde ja õigus"])
    }

    @Test func booksWithNoFinishComeLastMostRecentlyChangedFirst() {
        let books = [
            Self.book("Kevade", finished: nil, changed: Self.date(2026, 3, 1)),
            Self.book("Keisri hull", finished: Self.date(2025, 6, 1)),
            Self.book("Nukitsamees", finished: nil, changed: Self.date(2026, 9, 1)),
            Self.book("Tõde ja õigus", finished: Self.date(2026, 6, 1)),
        ]
        let read = sections(books)
        #expect(read.map(\.year) == [2026, 2025, nil])
        #expect(read.last?.titles == ["Nukitsamees", "Kevade"])
    }

    /// Late on New Year's Eve in New York it is already the next year in Greenwich,
    /// and early on New Year's Day in Tallinn it is still the last.
    @Test func theYearIsTheOneWhereTheReaderIs() {
        let newYork = Self.calendar(in: "America/New_York")
        let lateInNewYork = Self.date(2026, 12, 31, at: 23, in: newYork)
        #expect(sections([Self.book("Kevade", finished: lateInNewYork)], calendar: newYork).map(\.year) == [2026])
        let earlyInTallinn = Self.date(2027, 1, 1, at: 1)
        #expect(sections([Self.book("Kevade", finished: earlyInTallinn)]).map(\.year) == [2027])
    }
}
