import SwiftUI

/// The picture of a review that the reader can share: the book with its cover
/// and their rating, then their answers and their words, on the wash of the
/// cover's colour. It is a picture for someone else, so it keeps one size, the
/// shape of a story, and sets its text in points the reader's text size leaves
/// alone.
struct ReviewShareCard: View {
    let share: ReviewShare

    static let size = CGSize(width: 360, height: 640)

    @Environment(\.locale) private var locale

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            // The book and the review sit in the middle, clear of what a story
            // puts over its top and bottom, and a long review fills the room.
            VStack(alignment: .leading, spacing: 22) {
                header
                review
            }
            .frame(maxHeight: .infinity)
            footer
        }
        .padding(.horizontal, 28)
        .padding(.vertical, 40)
        .frame(width: Self.size.width, height: Self.size.height)
        .background(PageWash(sample: share.sample))
    }

    private var header: some View {
        HStack(alignment: .top, spacing: 18) {
            BookCover(title: share.title, photo: share.cover, width: 136)
            VStack(alignment: .leading, spacing: 8) {
                Text(verbatim: share.title)
                    .font(LoeFont.newsreader(size: 24))
                    .foregroundStyle(.loeInk)
                    .lineLimit(5)
                    .minimumScaleFactor(0.7)
                if let authors = share.authors {
                    Text(verbatim: authors)
                        .font(.system(size: 15))
                        .foregroundStyle(.loeSecondary)
                        .lineLimit(3)
                }
                if let rating = share.rating {
                    RatingStars(rating: rating, size: 15)
                        .padding(.top, 4)
                }
            }
        }
    }

    private var review: some View {
        let feelings = share.answers.chosen(for: .feeling)
        let ending = share.answers.chosen(for: .ending).first
        let recommend = share.answers.chosen(for: .recommend).first
        return VStack(alignment: .leading, spacing: 14) {
            if !feelings.isEmpty {
                Text(verbatim: feelings.map { locale.localized($0.name) }.joined(separator: " · "))
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.loeInk)
                    .layoutPriority(1)
            }
            if ending != nil || recommend != nil {
                HStack(alignment: .top, spacing: 28) {
                    if let ending {
                        fact("Surprising ending", ending)
                    }
                    if let recommend {
                        fact("Would recommend", recommend)
                    }
                }
                .layoutPriority(1)
            }
            if let text = share.text {
                // The largest size the words fit at, and the smallest cut short.
                ViewThatFits(in: .vertical) {
                    words(text, size: 19)
                    words(text, size: 17)
                    words(text, size: 15)
                }
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.loeCard, in: .rect(cornerRadius: 18))
        .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(.loeHairline))
    }

    private func fact(_ label: LocalizedStringKey, _ answer: ReviewChoice) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.system(size: 12))
                .foregroundStyle(.loeSecondary)
            Text(verbatim: locale.localized(answer.name))
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(.loeInk)
        }
    }

    private func words(_ text: String, size: CGFloat) -> some View {
        Text(verbatim: text)
            .font(.system(size: size))
            .lineSpacing(size * 0.15)
            .foregroundStyle(.loeInk)
    }

    private var footer: some View {
        HStack(alignment: .bottom) {
            Image(.loeTitle)
                .resizable()
                .scaledToFit()
                .frame(height: 26)
                .accessibilityLabel(Text(verbatim: "Loe"))
            Spacer()
            if let credit = share.credit {
                Text(credit == .ester ? "Cover: ESTER" : "Cover: Open Library")
                    .font(.system(size: 11))
                    .foregroundStyle(.loeSecondary)
            }
        }
    }
}
