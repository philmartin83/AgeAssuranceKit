import XCTest

final class DemoUITests: XCTestCase {
    @MainActor func testChangingAccountsUpdatesAccess() {
        let app = XCUIApplication()
        app.launch()
        func showsMessaging(_ decision: String) -> Bool {
            app.descendants(matching: .any)
                .matching(NSPredicate(format: "identifier == 'Messaging' AND value == %@", decision))
                .firstMatch.waitForExistence(timeout: 8)
        }
        XCTAssertTrue(showsMessaging("Allowed"))
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Scenario'")).firstMatch.tap()
        app.buttons["16–17 with limits"].tap()
        XCTAssertTrue(showsMessaging("Blocked"))
    }
}
