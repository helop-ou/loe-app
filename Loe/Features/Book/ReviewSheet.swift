import SwiftData
import SwiftUI

/// Writes or changes the reader's review of a book: a few questions to tap an
/// answer to, all optional, and their own words.
struct ReviewSheet: View {
    let book: ShelvedBook
    /// The review being changed, or nil for a new one.
    let review: Review?

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var answers: ReviewAnswers
    @State private var text: String
    @State private var confirmsDeletion = false

    init(book: ShelvedBook, review: Review?) {
        self.book = book
        self.review = review
        _answers = State(initialValue: review?.answers ?? ReviewAnswers())
        _text = State(initialValue: review?.text ?? "")
    }

    var body: some View {
        NavigationStack {
            Form {
                ReviewQuestions(answers: $answers)
                Section {
                    TextField("What stayed with you?", text: $text, axis: .vertical)
                        .lineLimit(4...)
                        .accessibilityIdentifier("review.words")
                } header: {
                    Text("In your own words")
                } footer: {
                    Text("Only you can see this. It's kept on this phone and in your own iCloud.")
                }
                if review != nil {
                    Section {
                        Button("Delete review", role: .destructive) { confirmsDeletion = true }
                    }
                }
            }
            .tint(.loeAccent)
            .loeNavigationTitle("Your review")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        if let review {
                            review.update(answers: answers, text: text)
                        } else {
                            Review.write(about: book, answers: answers, text: text, in: context)
                        }
                        dismiss()
                    }
                    .disabled(Review.isEmpty(answers: answers, text: text))
                }
            }
            .confirmationDialog("Delete this review?", isPresented: $confirmsDeletion, titleVisibility: .visible) {
                Button("Delete", role: .destructive) {
                    try? Review.delete(of: book, in: context)
                    dismiss()
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This can't be undone.")
            }
        }
    }
}

/// Each question with its answers to tap. Tapping an answer again takes it back.
struct ReviewQuestions: View {
    @Binding var answers: ReviewAnswers

    /// Room for „Mõtlemapanev“, the longest single word, with the icon and padding.
    @ScaledMetric(relativeTo: .callout) private var chipWidth = 140.0

    var body: some View {
        ForEach(ReviewQuestion.allCases, id: \.self) { question in
            Section {
                // Three short answers side by side, and a book's many sides two to a row.
                ChipGrid(minimumColumnWidth: question.takesMany ? chipWidth : chipWidth * 0.65, maximumColumns: question.takesMany ? 2 : 3) {
                    ForEach(question.choices, id: \.self) { choice in
                        // A plus says there is more to add, where a book can be several things.
                        ChoiceChip(chosen: answers.isChosen(choice, for: question), unchosenSymbol: question.takesMany ? "plus" : nil) {
                            answers.toggle(choice, for: question)
                        } label: {
                            Text(choice.name)
                        }
                        // "Yes" and "No" answer two questions, so a journey asks for one by its IDs.
                        .accessibilityIdentifier("review.\(question.rawValue).\(choice.rawValue)")
                    }
                }
                // Narrower margins than a form's, so three short answers fit on one line each.
                .listRowInsets(EdgeInsets(top: 12, leading: 14, bottom: 12, trailing: 14))
            } header: {
                Text(question.prompt)
            }
        }
    }
}
