import Foundation
import SwiftData
import Testing
@testable import Loe

struct ReviewTests {
    private let context: ModelContext
    private let monday = Date(timeIntervalSince1970: 1_800_000_000)
    private let kevade = CatalogueEdition(id: 1, erbID: "b10544215", title: "Kevade", authors: "Oskar Luts", pages: 260)
    private let laterEdition = CatalogueEdition(id: 2, erbID: "b11453679", title: "Kevade", authors: "Oskar Luts", pages: 300)
    private let halo = OpenLibraryBook(
        record: OpenLibraryRecord(workKey: "/works/OL18626W", isbn: "9780345451323", coverID: 210_551),
        title: "Halo: The Fall of Reach", authors: ["Eric S. Nylund"]
    )

    init() throws {
        let container = try ModelContainer(
            for: ShelvedBook.self, Review.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none)
        )
        context = ModelContext(container)
    }

    private func day(_ days: Double) -> Date {
        monday.addingTimeInterval(days * 86_400)
    }

    @discardableResult
    private func shelve(_ edition: CatalogueEdition, key: String? = nil, at date: Date? = nil) -> ShelvedBook {
        let book = ShelvedBook(edition: edition, workKey: key ?? CatalogueWork.key(for: edition), shelf: .read, now: date ?? monday)
        context.insert(book)
        return book
    }

    private func answers(_ picks: (ReviewChoice, ReviewQuestion)...) -> ReviewAnswers {
        var answers = ReviewAnswers()
        for (choice, question) in picks {
            answers.toggle(choice, for: question)
        }
        return answers
    }

    private func reviews() throws -> [Review] {
        try context.fetch(FetchDescriptor<Review>())
    }

    // MARK: Answers

    @Test func answersAreKeptByIDNotByTheWordsShown() {
        let picked = answers((.moving, .feeling), (.cosy, .feeling), (.no, .ending))
        #expect(picked.json == #"{"ending":["no"],"feeling":["cosy","moving"]}"#)
        #expect(ReviewAnswers(json: picked.json) == picked)
    }

    @Test func aQuestionThatTakesOneAnswerGivesUpTheOneItHad() {
        let picked = answers((.yes, .recommend), (.maybe, .recommend))
        #expect(picked.chosen(for: .recommend) == [.maybe])
    }

    @Test func aBookCanBeSeveralThingsAtOnce() {
        let picked = answers((.funny, .feeling), (.gripping, .feeling))
        #expect(picked.chosen(for: .feeling) == [.gripping, .funny])
    }

    @Test func pickingAnAnswerAgainTakesItBack() {
        let picked = answers((.aLittle, .ending), (.aLittle, .ending), (.sombre, .feeling), (.sombre, .feeling))
        #expect(picked.isEmpty)
        #expect(picked.json == "{}")
    }

    @Test func aChoiceAQuestionDoesNotOfferIsNotTaken() {
        let picked = answers((.maybe, .ending), (.cosy, .recommend))
        #expect(picked.isEmpty)
    }

    @Test func questionsAndChoicesThisVersionDoesNotKnowAreKept() {
        var picked = ReviewAnswers(json: #"{"feeling":["melancholy"],"pace":["slow"]}"#)
        #expect(!picked.isEmpty)
        #expect(picked.chosen(for: .feeling).isEmpty)
        picked.toggle(.funny, for: .feeling)
        #expect(picked.json == #"{"feeling":["funny","melancholy"],"pace":["slow"]}"#)
    }

    @Test(arguments: ["", "not json", #"{"feeling":"moving"}"#, "[]"])
    func answersThatCannotBeReadCountAsNone(json: String) {
        #expect(ReviewAnswers(json: json).isEmpty)
    }

    // MARK: Writing

    @Test func aReviewKeepsTheBooksKeysAndItsOwnID() {
        let book = shelve(kevade)
        let review = Review(about: book, answers: answers((.yes, .recommend)), text: "Arno ja Teele", now: day(1))
        let other = Review(about: book, answers: ReviewAnswers(), text: "", now: day(1))
        #expect(review.workKey == book.workKey)
        #expect(review.erbID == "b10544215")
        #expect(review.openLibraryKey == nil)
        #expect(UUID(uuidString: review.reviewID) != nil)
        #expect(review.reviewID != other.reviewID)
        #expect(review.answers.chosen(for: .recommend) == [.yes])
        #expect(review.text == "Arno ja Teele")
        #expect(review.writtenAt == day(1))
        #expect(review.editedAt == day(1))
    }

    @Test func aBookFromOpenLibraryIsKnownByItsWork() {
        let book = shelve(halo.work.editions[0])
        let review = Review(about: book, answers: ReviewAnswers(), text: "Spartans", now: monday)
        #expect(review.openLibraryKey == "/works/OL18626W")
    }

    @Test func theReadersWordsAreTrimmedAndBlankWordsAreNone() {
        let book = shelve(kevade)
        #expect(Review(about: book, answers: ReviewAnswers(), text: "\n  Toots!  \n\n").text == "Toots!")
        #expect(Review(about: book, answers: ReviewAnswers(), text: " \n ").text == nil)
        #expect(Review(about: book, answers: ReviewAnswers(), text: "Esimene.\n\nTeine.").text == "Esimene.\n\nTeine.")
    }

    @Test func aReviewWithNoAnswersAndNoWordsSaysNothing() {
        #expect(Review.isEmpty(answers: ReviewAnswers(), text: "  \n"))
        #expect(!Review.isEmpty(answers: ReviewAnswers(), text: "Toots"))
        #expect(!Review.isEmpty(answers: answers((.no, .ending)), text: ""))
    }

    @Test func editingKeepsWhenItWasWritten() {
        let book = shelve(kevade)
        let review = Review.write(about: book, answers: answers((.yes, .ending)), text: "First", in: context, now: monday)
        review.update(answers: answers((.no, .ending)), text: "Second", now: day(3))
        #expect(review.answers.chosen(for: .ending) == [.no])
        #expect(review.text == "Second")
        #expect(review.writtenAt == monday)
        #expect(review.editedAt == day(3))
    }

    // MARK: Which book

    @Test func aReviewIsAboutTheBookItWasWrittenOnAndNoOther() {
        let kevadeBook = shelve(kevade)
        let haloBook = shelve(halo.work.editions[0])
        let review = Review.write(about: kevadeBook, answers: ReviewAnswers(), text: "Kevade", in: context)
        #expect(review.isAbout(kevadeBook))
        #expect(!review.isAbout(haloBook))
    }

    @Test func aReviewOutlivesTheRecordItWasWrittenOnWhenTwoRecordsMerge() throws {
        let kept = shelve(kevade, at: monday)
        let other = shelve(kevade, key: "a later spelling|oskar luts", at: day(1))
        Review.write(about: other, answers: ReviewAnswers(), text: "Written on the other phone", in: context)
        #expect(try ShelvedBook.mergeDuplicates(in: context) == 1)
        #expect(try Review.latest(of: kept, among: reviews())?.text == "Written on the other phone")
    }

    @Test func aReviewOfAnotherEditionOfTheWorkIsFoundByItsWorkKey() throws {
        let book = shelve(kevade)
        let review = Review.write(about: book, answers: ReviewAnswers(), text: "Kevade", in: context)
        let laterBook = ShelvedBook(edition: laterEdition, workKey: book.workKey, shelf: .read)
        #expect(review.isAbout(laterBook))
    }

    @Test func aReviewOfABookFromOpenLibraryFollowsItsWorkUnderAnotherTitle() {
        let book = shelve(halo.work.editions[0])
        let review = Review.write(about: book, answers: ReviewAnswers(), text: "Halo", in: context)
        let renamed = OpenLibraryBook(record: halo.record, title: "The Fall of Reach", authors: ["Eric Nylund"])
        #expect(review.isAbout(ShelvedBook(edition: renamed.work.editions[0], workKey: "the fall of reach|eric nylund", shelf: .read)))
    }

    @Test func booksEnteredByHandKeepTheirReviewsApart() {
        let first = ShelvedBook(entered: EnteredBook(title: "Päevik"), shelf: .read)
        let second = ShelvedBook(entered: EnteredBook(title: "Päevik"), shelf: .read)
        context.insert(first)
        context.insert(second)
        let review = Review.write(about: first, answers: ReviewAnswers(), text: "Mine", in: context)
        #expect(review.isAbout(first))
        #expect(!review.isAbout(second))
    }

    @Test func thePageShowsTheReviewEditedLast() throws {
        let book = shelve(kevade)
        Review.write(about: book, answers: ReviewAnswers(), text: "This phone", in: context, now: day(2))
        let other = Review.write(about: book, answers: ReviewAnswers(), text: "The other phone", in: context, now: day(1))
        #expect(try Review.latest(of: book, among: reviews())?.text == "This phone")
        other.update(answers: ReviewAnswers(), text: "The other phone, later", now: day(3))
        #expect(try Review.latest(of: book, among: reviews())?.text == "The other phone, later")
    }

    // MARK: Deleting

    @Test func deletingTheReviewDeletesEveryCopyOfItAndNoOtherBooks() throws {
        let book = shelve(kevade)
        let haloBook = shelve(halo.work.editions[0])
        Review.write(about: book, answers: ReviewAnswers(), text: "This phone", in: context, now: day(2))
        Review.write(about: book, answers: ReviewAnswers(), text: "The other phone", in: context, now: day(1))
        Review.write(about: haloBook, answers: ReviewAnswers(), text: "Halo", in: context)
        try Review.delete(of: book, in: context)
        #expect(try reviews().map(\.text) == ["Halo"])
    }

    @Test func aBookWithAReviewAsksBeforeItIsRemoved() throws {
        let book = ShelvedBook(edition: kevade, workKey: CatalogueWork.key(for: kevade), shelf: .wantToRead, now: monday)
        context.insert(book)
        #expect(!book.keepsSomethingOfTheReaders(among: try reviews()))
        Review.write(about: book, answers: answers((.no, .ending)), text: "", in: context)
        #expect(book.keepsSomethingOfTheReaders(among: try reviews()))
    }

    @Test func removingABookTakesItsReviewsWithIt() throws {
        let book = shelve(kevade)
        let haloBook = shelve(halo.work.editions[0])
        Review.write(about: book, answers: ReviewAnswers(), text: "Kevade", in: context)
        Review.write(about: haloBook, answers: ReviewAnswers(), text: "Halo", in: context)
        try ShelvedBook.remove(book, in: context)
        #expect(try context.fetch(FetchDescriptor<ShelvedBook>()).map(\.title) == ["Halo: The Fall of Reach"])
        #expect(try reviews().map(\.text) == ["Halo"])
    }
}
