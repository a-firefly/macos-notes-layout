import Foundation
import Testing
import XCUIAutomation

@MainActor
struct notesUITests {
    @Test func minimumWidthKeepsBothPaneButtonsAccessible() throws {
        let app = XCUIApplication()
        app.launch()
        let window = app.windows.firstMatch
        try #require(window.waitForExistence(timeout: 5))
        let navigator = window.buttons["toggleNavigator"]
        let inspector = window.buttons["toggleInspector"]
        try #require(navigator.waitForExistence(timeout: 3))

        let rightEdge = window.coordinate(withNormalizedOffset: CGVector(dx: 1, dy: 0.5))
        let minimum = window.coordinate(withNormalizedOffset: CGVector(dx: 0, dy: 0.5))
            .withOffset(CGVector(dx: 600, dy: 0))
        rightEdge.click(forDuration: 0.2, thenDragTo: minimum)
        try #require(abs(window.frame.width - 761) <= 1)
        let leftEdge = window.frame.minX
        #expect(window.searchFields["noteSearch"].isHittable)
        #expect(inspector.isHittable)
        navigator.click()
        try #require(navigator.wait(for: \.isEnabled, toEqual: true, timeout: 3))
        try #require(abs(window.frame.width - 480) <= 1)
        #expect(window.frame.minX == leftEdge)
        #expect(window.searchFields["noteSearch"].isHittable)
        try #require(inspector.isHittable)
        inspector.click()
        try #require(inspector.wait(for: \.isEnabled, toEqual: true, timeout: 3))
        #expect(abs(window.frame.width - 741) <= 1)
        #expect(window.frame.minX == leftEdge)
        #expect(navigator.isHittable)
        inspector.click()
        try #require(inspector.wait(for: \.isEnabled, toEqual: true, timeout: 3))
        #expect(abs(window.frame.width - 480) <= 1)
        #expect(window.frame.minX == leftEdge)
        navigator.click()
        try #require(navigator.wait(for: \.isEnabled, toEqual: true, timeout: 3))
        #expect(abs(window.frame.width - 761) <= 1)
        #expect(window.frame.minX == leftEdge)
    }
}
