import XCTest

/// Writes a review of a book that was read, changes it, deletes it, and sees it
/// go with the book. Shares one as a picture.
final class ReviewJourneyTests: JourneyTestCase {
    @MainActor
    private func card(containing text: String, in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", text)).firstMatch
    }

    @MainActor
    func testWritesChangesAndDeletesAReview() {
        let app = launch()

        app.tabBars.buttons["Search"].tap()
        let field = app.searchFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText("keisri hull")
        let result = app.staticTexts["Keisri hull"].firstMatch
        XCTAssertTrue(result.waitForExistence(timeout: 5))
        result.tap()
        let add = app.buttons["Add to shelf"]
        XCTAssertTrue(add.waitForExistence(timeout: 5))
        add.tap()
        app.buttons["Reading"].firstMatch.tap()

        // A review is offered once the book is read.
        let shelf = app.buttons["Shelf: Reading"]
        XCTAssertTrue(shelf.waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["Write a review"].exists)
        shelf.tap()
        app.buttons["Read"].firstMatch.tap()
        let write = app.buttons["Write a review"]
        XCTAssertTrue(write.waitForExistence(timeout: 5))
        write.tap()

        // Nothing to save until something is said.
        let save = app.buttons["Save"]
        XCTAssertTrue(save.waitForExistence(timeout: 5))
        XCTAssertFalse(save.isEnabled)
        app.buttons["review.feeling.moving"].tap()
        app.buttons["review.feeling.gripping"].tap()
        app.buttons["review.ending.aLittle"].tap()
        app.buttons["review.recommend.yes"].tap()
        XCTAssertTrue(save.isEnabled)
        let words = app.descendants(matching: .any)["review.words"]
        words.tap()
        words.typeText("Toots, most of all.")
        attach("review-sheet", app)
        save.tap()

        XCTAssertTrue(app.staticTexts["Your review"].waitForExistence(timeout: 5))
        XCTAssertTrue(card(containing: "Moving, Gripping", in: app).exists)
        XCTAssertTrue(card(containing: "A little", in: app).exists)
        XCTAssertTrue(card(containing: "Toots, most of all.", in: app).exists)
        XCTAssertFalse(write.exists)
        attach("review-card", app)

        // Tapping an answer again takes it back, and a question that takes one
        // answer gives up the one it had.
        app.buttons["Edit"].tap()
        XCTAssertTrue(save.waitForExistence(timeout: 5))
        app.buttons["review.feeling.gripping"].tap()
        app.buttons["review.recommend.maybe"].tap()
        save.tap()
        XCTAssertTrue(card(containing: "Maybe", in: app).waitForExistence(timeout: 5))
        XCTAssertFalse(card(containing: "Gripping", in: app).exists)
        XCTAssertTrue(card(containing: "Moving", in: app).exists)

        app.buttons["Edit"].tap()
        let delete = app.buttons["Delete review"]
        // It is the last thing in the sheet, below the questions and the words.
        XCTAssertTrue(save.waitForExistence(timeout: 5))
        app.swipeUp()
        XCTAssertTrue(delete.waitForExistence(timeout: 5))
        delete.tap()
        XCTAssertTrue(app.staticTexts["Delete this review?"].waitForExistence(timeout: 5))
        attach("review-delete", app)
        app.buttons["Delete"].tap()
        XCTAssertTrue(write.waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["Your review"].exists)

        // Removing the book takes its review with it.
        write.tap()
        XCTAssertTrue(save.waitForExistence(timeout: 5))
        app.buttons["review.feeling.funny"].tap()
        save.tap()
        XCTAssertTrue(app.staticTexts["Your review"].waitForExistence(timeout: 5))
        app.buttons["Shelf: Read"].tap()
        app.buttons["Remove from shelves"].tap()
        XCTAssertTrue(app.staticTexts["Remove this book?"].waitForExistence(timeout: 5))
        XCTAssertTrue(card(containing: "dates, review and cover photo", in: app).exists)
        app.buttons["Remove"].tap()
        XCTAssertTrue(add.waitForExistence(timeout: 5))
        add.tap()
        app.buttons["Read"].firstMatch.tap()
        XCTAssertTrue(write.waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["Your review"].exists)
    }

    /// Shares a review as a picture: a look at it first, then the system's share
    /// sheet, handed the picture under the book's title.
    @MainActor
    func testSharesAReviewAsAPicture() {
        let app = launch()

        app.tabBars.buttons["Search"].tap()
        let field = app.searchFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText("keisri hull")
        let result = app.staticTexts["Keisri hull"].firstMatch
        XCTAssertTrue(result.waitForExistence(timeout: 5))
        result.tap()
        let add = app.buttons["Add to shelf"]
        XCTAssertTrue(add.waitForExistence(timeout: 5))
        add.tap()
        app.buttons["Read"].firstMatch.tap()
        let write = app.buttons["Write a review"]
        XCTAssertTrue(write.waitForExistence(timeout: 5))
        write.tap()
        let save = app.buttons["Save"]
        XCTAssertTrue(save.waitForExistence(timeout: 5))
        app.buttons["review.feeling.funny"].tap()
        app.buttons["review.recommend.maybe"].tap()
        let words = app.descendants(matching: .any)["review.words"]
        words.tap()
        words.typeText("Toots, most of all.")
        save.tap()

        let share = app.buttons["Share"]
        XCTAssertTrue(share.waitForExistence(timeout: 5))
        share.tap()

        // The picture shows the book and the review, before it goes anywhere.
        XCTAssertTrue(app.navigationBars["Share your review"].waitForExistence(timeout: 5))
        XCTAssertTrue(card(containing: "Toots, most of all.", in: app).exists)
        XCTAssertTrue(app.staticTexts["Would recommend"].exists)
        XCTAssertTrue(app.staticTexts["Maybe"].exists)
        let send = app.buttons["review.picture.share"]
        XCTAssertTrue(send.waitForExistence(timeout: 5))
        attach("review-share", app)
        send.tap()

        // The share sheet names what it was handed. Its actions are drawn by
        // another process and never reach the app's elements.
        XCTAssertTrue(app.navigationBars["Keisri hull"].waitForExistence(timeout: 10))
        attach("review-share-sheet", app)
    }
}
