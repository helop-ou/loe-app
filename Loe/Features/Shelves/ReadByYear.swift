import Foundation

/// The Read shelf by the year each book was finished.
enum ReadByYear {
    struct Section: Identifiable {
        /// Nil for the books with no finish date.
        let year: Int?
        let books: [ShelvedBook]

        var id: Int? { year }
    }

    static func sections(of books: [ShelvedBook], calendar: Calendar = .current) -> [Section] {
        var years: [Int: [ShelvedBook]] = [:]
        var undated: [ShelvedBook] = []
        for book in books {
            if let finished = book.finishedAt {
                years[calendar.component(.year, from: finished), default: []].append(book)
            } else {
                undated.append(book)
            }
        }
        var sections = years.keys.sorted(by: >).map { year in
            Section(year: year, books: years[year, default: []].sorted(by: latestFinishFirst))
        }
        if !undated.isEmpty {
            sections.append(Section(year: nil, books: undated.sorted { $0.updatedAt > $1.updatedAt }))
        }
        return sections
    }

    // Equal finishes go by title, so the order is the same on every launch.
    private static func latestFinishFirst(_ a: ShelvedBook, _ b: ShelvedBook) -> Bool {
        if a.finishedAt != b.finishedAt {
            return (a.finishedAt ?? .distantPast) > (b.finishedAt ?? .distantPast)
        }
        return a.title.localizedStandardCompare(b.title) == .orderedAscending
    }
}
