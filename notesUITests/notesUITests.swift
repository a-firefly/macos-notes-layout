import Foundation
import Testing
import XCUIAutomation

@MainActor
@Suite(.serialized)
struct notesUITests {
    @Test func toolbarTracksReaderEdgesAndCenter() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleShowScrollBars", "WhenScrolling"]
        app.launch()
        defer { app.terminate() }
        let window = app.windows.firstMatch
        try #require(window.waitForExistence(timeout: 5))
        let nav = window.buttons["toggleNavigator"]
        let info = window.buttons["toggleInspector"]
        let search = window.searchFields["noteSearch"]
        let details = window.buttons["showDetails"]
        let history = window.buttons["previousLocation"]
        let edge = window.coordinate(withNormalizedOffset: CGVector(dx: 1, dy: 0.5))
        let target = window.coordinate(withNormalizedOffset: CGVector(dx: 0, dy: 0.5))
            .withOffset(CGVector(dx: 920, dy: 0))
        edge.click(forDuration: 0.2, thenDragTo: target)

        func check(_ left: Bool, _ right: Bool) throws {
            let navigator = window.groups["navigator"]
            let inspector = window.groups["inspector"]
            try #require(navigator.exists == left)
            try #require(inspector.exists == right)
            let start = left ? navigator.frame.maxX + 1 : window.frame.minX
            let end = right ? inspector.frame.minX - 1 : window.frame.maxX
            try #require(search.isHittable)
            try #require(details.isHittable)
            #expect(abs(search.frame.midX - (start + end) / 2) <= 2)
            #expect(search.frame.maxX < details.frame.minX)
            #expect(nav.frame.minX - window.frame.minX < 120)
            #expect(window.frame.maxX - info.frame.maxX < 24)
            let gap = (right ? end : info.frame.minX) - details.frame.maxX
            #expect((0...20).contains(gap))
            #expect(details.frame.width <= 40)
            if left {
                #expect(history.isHittable)
                #expect((0...20).contains(history.frame.minX - start))
            } else {
                try #require(history.isHittable)
                #expect((0...30).contains(history.frame.minX - nav.frame.maxX))
            }
        }

        try check(true, false)
        info.click()
        try #require(info.wait(for: \.isEnabled, toEqual: true, timeout: 3))
        try check(true, true)
        nav.click()
        try #require(nav.wait(for: \.isEnabled, toEqual: true, timeout: 3))
        try check(false, true)
        info.click()
        try #require(info.wait(for: \.isEnabled, toEqual: true, timeout: 3))
        try check(false, false)
        #expect(history.isHittable)
        #expect(search.frame.width < 240)
    }

    @Test(arguments: ["Always", "WhenScrolling"])
    func locationControlsStayInsideReadingArea(scrollerStyle: String) throws {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleShowScrollBars", scrollerStyle]
        app.launch()
        defer { app.terminate() }
        let window = app.windows.firstMatch
        try #require(window.waitForExistence(timeout: 5))
        let navigator = window.groups["navigator"]
        try #require(navigator.waitForExistence(timeout: 3))
        let previous = window.buttons["previousLocation"]
        let next = window.buttons["nextLocation"]
        let search = window.searchFields["noteSearch"]
        let titles = window.staticTexts.matching(NSPredicate(format: "label == %@ OR value == %@", "notes", "notes"))
        let title = titles.firstMatch

        func resizeWindow(to width: CGFloat) throws {
            let edge = window.coordinate(withNormalizedOffset: CGVector(dx: 1, dy: 0.5))
            let destination = window.coordinate(withNormalizedOffset: CGVector(dx: 0, dy: 0.5))
                .withOffset(CGVector(dx: width, dy: 0))
            edge.click(forDuration: 0.2, thenDragTo: destination)
            // Only require the intended width range; alignment assertions
            // below use actual control frames rather than the mouse target.
            try #require((width - 30...width + 30).contains(window.frame.width))
        }
        func expectAligned() throws {
            try #require(previous.exists || previous.waitForExistence(timeout: 3))
            try #require(next.exists || next.waitForExistence(timeout: 3))
            #expect(previous.isHittable)
            #expect(previous.frame.minX >= navigator.frame.maxX)
            #expect(previous.frame.minX <= navigator.frame.maxX + 20)
            #expect(next.frame.maxX <= search.frame.minX)
            try #require(title.exists || title.waitForExistence(timeout: 3))
            #expect(titles.count == 1)
            #expect(title.frame.minX >= next.frame.maxX)
            #expect(title.frame.maxX <= search.frame.minX)
            #expect(!next.isEnabled)
            #expect(abs(search.frame.midX - (navigator.frame.maxX + window.frame.maxX) / 2) <= 2)
        }
        try resizeWindow(to: 860)
        try expectAligned()
        try resizeWindow(to: 1200)
        try expectAligned()

        let divider = navigator.coordinate(withNormalizedOffset: CGVector(dx: 1, dy: 0.5))
        divider.click(forDuration: 0.2, thenDragTo: divider.withOffset(CGVector(dx: 120, dy: 0)))
        try #require(abs(navigator.frame.width - 400) <= 1)
        try expectAligned()
        try resizeWindow(to: 1000)
        try expectAligned()

        let widenedDivider = navigator.coordinate(withNormalizedOffset: CGVector(dx: 1, dy: 0.5))
        widenedDivider.click(forDuration: 0.2, thenDragTo: widenedDivider.withOffset(CGVector(dx: -180, dy: 0)))
        try #require(abs(navigator.frame.width - 220) <= 1)
        try expectAligned()
        #expect(window.buttons["toggleNavigator"].isHittable)
        #expect(window.buttons["toggleInspector"].isHittable)
        #expect(search.isHittable)
    }

    @Test(arguments: ["navigator", "inspector"])
    func hidingPaneAfterDraggingDividerKeepsItHidden(pane: String) throws {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleShowScrollBars", "WhenScrolling"]
        app.launch()
        defer { app.terminate() }
        let window = app.windows.firstMatch
        try #require(window.waitForExistence(timeout: 5))
        let rightEdge = window.coordinate(withNormalizedOffset: CGVector(dx: 1, dy: 0.5))
        let narrower = window.coordinate(withNormalizedOffset: CGVector(dx: 0, dy: 0.5))
            .withOffset(CGVector(dx: 900, dy: 0))
        rightEdge.click(forDuration: 0.2, thenDragTo: narrower)
        try #require(abs(window.frame.width - 900) <= 10)
        let button = window.buttons[pane == "navigator" ? "toggleNavigator" : "toggleInspector"]
        try #require(button.waitForExistence(timeout: 3))
        let panel = window.groups[pane]
        if pane == "inspector" {
            button.click()
            try #require(button.wait(for: \.isEnabled, toEqual: true, timeout: 3))
        }
        try #require(panel.exists)
        let originalWidth = panel.frame.width
        let divider = panel.coordinate(withNormalizedOffset: CGVector(dx: pane == "navigator" ? 1 : 0, dy: 0.5))
        divider.click(forDuration: 0.2, thenDragTo: divider.withOffset(CGVector(dx: pane == "navigator" ? 10 : -10, dy: 0)))
        try #require(abs(panel.frame.width - originalWidth - 10) <= 1)
        button.click()
        try #require(button.wait(for: \.isEnabled, toEqual: true, timeout: 3))
        #expect(!panel.exists)
        #expect(button.label == (pane == "navigator" ? "显示导航器" : "显示检查器"))
        button.click()
        try #require(button.wait(for: \.isEnabled, toEqual: true, timeout: 3))
        #expect(panel.exists)
        #expect(abs(panel.frame.width - originalWidth - 10) <= 1)
    }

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
