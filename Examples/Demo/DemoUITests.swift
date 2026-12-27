import XCTest

final class DemoUITests: XCTestCase {
    @MainActor func testChangingAccountsUpdatesAccess() {
        let app = XCUIApplication()
        continueAfterFailure = false
        app.launch()
        func showsMessaging(_ decision: String) -> Bool {
            app.descendants(matching: .any)
                .matching(NSPredicate(format: "identifier == 'Messaging' AND value == %@", decision))
                .firstMatch.waitForExistence(timeout: 45)
        }
        XCTAssertTrue(showsMessaging("Allowed"))
        let picker = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Scenario'")).firstMatch
        XCTAssertTrue(picker.waitForExistence(timeout: 45))
        picker.tap()
        let option = app.buttons["16–17 with limits"]
        XCTAssertTrue(option.waitForExistence(timeout: 45))
        option.tap()
        XCTAssertTrue(showsMessaging("Blocked"))
    }
}
