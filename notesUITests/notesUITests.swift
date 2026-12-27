import Foundation
import Testing
import XCUIAutomation

@MainActor
@Suite(.serialized)
struct notesUITests {
    @Test(arguments: ["Always", "WhenScrolling"])
    func openingInspectorWithNavigatorPreservesRenderedNote(scrollerStyle: String) throws {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleShowScrollBars", scrollerStyle]
        app.launch()
        defer { app.terminate() }
        let window = app.windows.firstMatch
        let note = window.descendants(matching: .any)["noteView"].firstMatch
        try #require(note.waitForExistence(timeout: 5))
        let original = window.frame
        let size = note.frame.size
        let inspector = window.buttons["toggleInspector"]
        try #require(inspector.isEnabled)
        inspector.click()
        try #require(inspector.wait(for: \.isEnabled, toEqual: true, timeout: 3))
        #expect(window.groups["inspector"].exists)
        #expect(abs(note.frame.width - size.width) < 0.01)
        #expect(abs(note.frame.height - size.height) < 0.01)

        // On a narrow display the navigator was replaced, so bring it back.
        let restore = window.groups["navigator"].exists ? inspector : window.buttons["toggleNavigator"]
        restore.click()
        try #require(restore.wait(for: \.isEnabled, toEqual: true, timeout: 3))
        #expect(window.groups["navigator"].exists)
        #expect(abs(note.frame.width - size.width) < 0.01)
        #expect(abs(note.frame.height - size.height) < 0.01)
        #expect(window.frame == original)
    }

    @Test func minimumWidthKeepsBothPaneButtonsAccessible() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleShowScrollBars", "WhenScrolling"]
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

    @Test(arguments: ["Always", "WhenScrolling"])
    func sidebarKeepsRenderedNoteSize(scrollerStyle: String) throws {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleShowScrollBars", scrollerStyle]
        app.launch()
        defer { app.terminate() }
        let window = app.windows.firstMatch
        let navigator = window.buttons["toggleNavigator"]
        try #require(navigator.waitForExistence(timeout: 5))
        navigator.click()
        try #require(navigator.wait(for: \.isEnabled, toEqual: true, timeout: 3))
        let edge = window.coordinate(withNormalizedOffset: CGVector(dx: 1, dy: 0.5))
        let desired = window.coordinate(withNormalizedOffset: CGVector(dx: 0, dy: 0.5))
            .withOffset(CGVector(dx: 1000, dy: 0))
        edge.click(forDuration: 0.2, thenDragTo: desired)

        let note = window.descendants(matching: .any)["noteView"].firstMatch
        try #require(note.waitForExistence(timeout: 3))
        let original = window.frame
        let size = note.frame.size
        try #require(abs(size.width - 800) < 0.01)
        for button in [window.buttons["toggleInspector"], navigator] {
            try #require(button.isEnabled)
            button.click()
            try #require(button.wait(for: \.isEnabled, toEqual: true, timeout: 3))
            #expect(window.frame.minX == original.minX)
            #expect(window.frame.width > original.width)
            #expect(abs(note.frame.width - size.width) < 0.01)
            #expect(abs(note.frame.height - size.height) < 0.01)
            button.click()
            try #require(button.wait(for: \.isEnabled, toEqual: true, timeout: 3))
            #expect(window.frame == original)
            #expect(abs(note.frame.width - size.width) < 0.01)
            #expect(abs(note.frame.height - size.height) < 0.01)
        }
    }
}
