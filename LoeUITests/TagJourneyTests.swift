import XCTest

/// A book's tags each open the books under that heading, and each of those opens
/// its own page.
final class TagJourneyTests: JourneyTestCase {
    @MainActor
    func testATagListsTheBooksUnderIt() {
        let app = launch()
        app.tabBars.buttons["Search"].tap()
        let field = app.searchFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText("kevade luts")
        let result = app.staticTexts["Kevade"].firstMatch
        XCTAssertTrue(result.waitForExistence(timeout: 5))
        result.tap()

        // „Kevade“ is a school story, and so are the others the list holds.
        let tag = app.buttons["School stories"]
        XCTAssertTrue(tag.waitForExistence(timeout: 5))
        attach("tag-on-the-page", app)
        tag.tap()
        XCTAssertTrue(app.staticTexts["Most often published first"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.navigationBars["School stories"].exists)
        let other = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Palun, härra õpetaja!'")).firstMatch
        XCTAssertTrue(other.waitForExistence(timeout: 5))
        attach("tagged-books", app)

        other.tap()
        XCTAssertTrue(app.staticTexts["Translated from Hungarian"].waitForExistence(timeout: 5))
        attach("tagged-book", app)
    }
}
