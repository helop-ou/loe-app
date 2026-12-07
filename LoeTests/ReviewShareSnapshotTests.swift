import SwiftUI
import Testing
@testable import Loe

/// The picture of a review keeps its size at the largest text size, so its third
/// look is the second's by day.
@MainActor
struct ReviewShareSnapshotTests {
    private static func answers(_ picks: (ReviewChoice, ReviewQuestion)...) -> ReviewAnswers {
        var answers = ReviewAnswers()
        for (choice, question) in picks {
            answers.toggle(choice, for: question)
        }
        return answers
    }

    /// A plum cover with a lighter band.
    private static let cover: Data = UIGraphicsImageRenderer(size: CGSize(width: 300, height: 450)).jpegData(withCompressionQuality: 0.9) { context in
        UIColor(red: 0.42, green: 0.2, blue: 0.36, alpha: 1).setFill()
        context.fill(CGRect(x: 0, y: 0, width: 300, height: 450))
        UIColor(red: 0.93, green: 0.82, blue: 0.62, alpha: 1).setFill()
        context.fill(CGRect(x: 0, y: 270, width: 300, height: 60))
    }

    private static var coverSample: LoeTone.Sample? {
        UIImage(data: cover)?.cgImage.flatMap { LoeTone.sample(from: $0) }
    }

    // Every question answered, the reader's words, and a cover found on Open
    // Library, which the picture credits.
    @Test(arguments: Snapshot.Look.all)
    func aReviewWithAFoundCover(look: Snapshot.Look) throws {
        let share = ReviewShare(
            title: "Kevade",
            authors: "Oskar Luts",
            rating: 4,
            answers: Self.answers((.moving, .feeling), (.funny, .feeling), (.aLittle, .ending), (.yes, .recommend)),
            text: "Arno's first school year, and Toots most of all. I laughed more than I expected, and the end of the term came too soon.",
            cover: Self.cover,
            credit: .openLibrary,
            sample: Self.coverSample
        )
        try Snapshot.verify(ReviewShareCard(share: share).frame(maxWidth: .infinity), named: "review-share", look: look)
    }

    // Words too long for the picture are set smaller, then cut short. A book with
    // no cover has its card.
    @Test(arguments: Snapshot.Look.all)
    func aLongReviewOfABookWithItsCard(look: Snapshot.Look) throws {
        let share = ReviewShare(
            title: "Mees, kes teadis ussisõnu",
            authors: "Andrus Kivirähk",
            rating: nil,
            answers: Self.answers((.thoughtProvoking, .feeling), (.maybe, .recommend)),
            text: String(repeating: "Leemet is the last boy in the forest who speaks the language of snakes, and the village wants none of it. ", count: 8)
        )
        try Snapshot.verify(ReviewShareCard(share: share).frame(maxWidth: .infinity), named: "review-share-long", look: look)
    }
}
