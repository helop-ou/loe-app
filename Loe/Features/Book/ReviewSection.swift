import SwiftData
import SwiftUI

/// On a book's page: the reader's review, or the way to write one once the book
/// is read.
struct ReviewSection: View {
    let book: ShelvedBook

    @Query private var reviews: [Review]
    @State private var writing = false
    @State private var shared: Review?

    var body: some View {
        let review = Review.latest(of: book, among: reviews)
        Group {
            if let review {
                ReviewCard(answers: review.answers, text: review.text, writtenAt: review.writtenAt) {
                    writing = true
                } onShare: {
                    shared = review
                }
                .sheet(item: $shared) { ReviewShareSheet(book: book, review: $0) }
            } else if book.shelf == .read {
                Button { writing = true } label: {
                    Label("Write a review", systemImage: "square.and.pencil")
                }
                .font(.body.weight(.semibold))
                .tint(.loeAccent)
            }
        }
        .sheet(isPresented: $writing) {
            ReviewSheet(book: book, review: review)
        }
    }
}

/// A review as the page shows it: each answered question with its answer, then
/// the reader's own words.
struct ReviewCard: View {
    let answers: ReviewAnswers
    let text: String?
    let writtenAt: Date
    let onEdit: () -> Void
    let onShare: () -> Void

    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        // Share and Edit go under the heading at the largest text sizes, where
        // beside it there is no room.
        let stacked = dynamicTypeSize.isAccessibilitySize
        let header = stacked
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline))
        VStack(alignment: .leading, spacing: 14) {
            header {
                Text("Your review")
                    .loeHeading(.section)
                    .foregroundStyle(.loeInk)
                if !stacked {
                    Spacer()
                }
                HStack(spacing: 22) {
                    Button(action: onShare) {
                        Label("Share", systemImage: "square.and.arrow.up")
                            .labelStyle(.iconOnly)
                    }
                    Button("Edit", action: onEdit)
                }
                .font(.subheadline.weight(.semibold))
                .tint(.loeAccent)
            }
            ForEach(ReviewQuestion.allCases.filter { !answers.chosen(for: $0).isEmpty }, id: \.self) { question in
                VStack(alignment: .leading, spacing: 2) {
                    Text(question.prompt)
                        .font(.footnote)
                        .foregroundStyle(.loeSecondary)
                    Text(verbatim: answers.chosen(for: question).map { locale.localized($0.name) }.joined(separator: ", "))
                        .foregroundStyle(.loeInk)
                }
                .accessibilityElement(children: .combine)
            }
            if let text {
                Text(verbatim: text)
                    .foregroundStyle(.loeInk)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Text("Written \(writtenAt.formatted(Date.FormatStyle(date: .long, time: .omitted, locale: locale)))")
                .font(.footnote)
                .foregroundStyle(.loeSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(.loeCard, in: .rect(cornerRadius: 18))
        .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(.loeHairline))
    }
}
