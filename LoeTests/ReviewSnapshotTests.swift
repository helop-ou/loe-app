import SwiftUI
import Testing
@testable import Loe

@MainActor
struct ReviewSnapshotTests {
    /// Noon in Greenwich, which is the same day in Tallinn and on CI.
    private static let written: Date = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        return calendar.date(from: DateComponents(year: 2026, month: 11, day: 24, hour: 12))!
    }()

    private static func answers(_ picks: (ReviewChoice, ReviewQuestion)...) -> ReviewAnswers {
        var answers = ReviewAnswers()
        for (choice, question) in picks {
            answers.toggle(choice, for: question)
        }
        return answers
    }

    // Every question answered with the reader's own words, and a review of answers alone.
    @Test(arguments: Snapshot.Look.all)
    func aReviewOnABooksPage(look: Snapshot.Look) throws {
        let cards = VStack(alignment: .leading, spacing: 28) {
            ReviewCard(
                answers: Self.answers((.moving, .feeling), (.thoughtProvoking, .feeling), (.aLittle, .ending), (.yes, .recommend)),
                text: "Arno's first school year, and Toots most of all. I laughed more than I expected.",
                writtenAt: Self.written
            ) {} onShare: {}
            ReviewCard(answers: Self.answers((.maybe, .recommend)), text: nil, writtenAt: Self.written) {} onShare: {}
        }
        // A window, so the lines wrap at the largest text size as they do on the page.
        try Snapshot.verify(
            cards.frame(maxWidth: .infinity, alignment: .leading).padding(20), named: "review-card", look: look, on: .window
        )
    }
}
