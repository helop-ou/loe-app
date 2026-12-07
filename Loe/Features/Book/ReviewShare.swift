import CoreTransferable
import SwiftUI
import UniformTypeIdentifiers

/// What the picture of a review shows: the book with its cover, the reader's
/// rating, their answers and their words. Made on the phone from what it
/// already has. See docs/library.md, "Sharing a review".
struct ReviewShare {
    enum Credit: Equatable {
        case openLibrary
        case ester
    }

    let title: String
    let authors: String?
    let rating: Int?
    let answers: ReviewAnswers
    let text: String?
    /// The reader's photo, else the cover the phone keeps for the book, else nil
    /// for the card with the title.
    var cover: Data?
    /// Whose cover it is, said on the picture. Nil for the reader's photo or the card.
    var credit: Credit?
    /// The cover's colour, for the wash behind the picture.
    var sample: LoeTone.Sample?

    /// Nobody is asked for a cover: one the phone doesn't have already is left out,
    /// and the card stands in.
    static func of(_ review: Review, about book: ShelvedBook, covers: Covers, asksESTER: Bool) async -> ReviewShare {
        var share = ReviewShare(
            title: book.title,
            authors: book.authors?.replacingOccurrences(of: "; ", with: ", "),
            rating: book.rating,
            answers: review.answers,
            text: review.text
        )
        if let photo = book.coverPhoto {
            share.cover = photo
            share.sample = book.coverSample
        } else if let art = book.coverArt?.allowed(asksESTER: asksESTER), let kept = await covers.kept(art) {
            share.cover = kept.data
            share.credit = art.isESTERs ? .ester : .openLibrary
            share.sample = kept.sample
        }
        return share
    }

    /// The picture at 1080 by 1920 pixels, the shape of a story, in Loe's look by
    /// day or by night and in the language Loe shows.
    func picture(dark: Bool, locale: Locale) -> ReviewPicture? {
        let renderer = ImageRenderer(content: ReviewShareCard(share: self)
            .environment(\.colorScheme, dark ? .dark : .light)
            .environment(\.locale, locale))
        renderer.scale = 3
        renderer.isOpaque = true
        guard let image = renderer.uiImage, let png = image.pngData() else { return nil }
        return ReviewPicture(image: image, png: png, name: fileName)
    }

    /// The book's title, as a name a file can have.
    var fileName: String {
        let name = title
            .components(separatedBy: CharacterSet(charactersIn: "/\\:").union(.newlines))
            .joined(separator: " ")
            .split(whereSeparator: \.isWhitespace)
            .joined(separator: " ")
        return name.isEmpty ? "Loe" : String(name.prefix(80))
    }
}

/// The picture of a review, handed to the system's share sheet as a PNG named
/// for the book.
nonisolated struct ReviewPicture: Transferable {
    let image: UIImage
    let png: Data
    let name: String

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .png) { $0.png }
            .suggestedFileName { $0.name }
    }
}
