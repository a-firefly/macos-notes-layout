import AppKit
import Testing
import XCUIAutomation

@MainActor
@Suite(.serialized)
struct notesUITests {
    private func visibleScreen(of window: XCUIElement) throws -> CGRect {
        // XCUI uses the top-left of the primary screen. AppKit uses its bottom-left.
        let frame = window.frame
        let screens = NSScreen.screens
        let top = try #require(screens.first).frame.maxY
        let center = CGPoint(x: frame.midX, y: top - frame.midY)
        return try #require(screens.first { $0.frame.contains(center) }).visibleFrame
    }

    private func resize(_ window: XCUIElement, to width: CGFloat) throws {
        let frame = window.frame
        let screen = try visibleScreen(of: window)
        let target = min(width, max(frame.width, screen.maxX - frame.minX))
        let edge = window.coordinate(withNormalizedOffset: CGVector(dx: 1, dy: 0.5))
        let destination = window.coordinate(withNormalizedOffset: CGVector(dx: 0, dy: 0.5))
            .withOffset(CGVector(dx: target, dy: 0))
        edge.click(forDuration: 0.2, thenDragTo: destination)
        try #require(abs(window.frame.width - target) <= 30)
    }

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
        try resize(window, to: 920)
        let canShowBoth = window.frame.width + 261 <= (try visibleScreen(of: window)).width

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
            #expect(right ? abs(gap - 8) <= 2 : (0...20).contains(gap))
            #expect(details.frame.width <= 40)
            if left {
                #expect(history.isHittable)
                #expect(abs(history.frame.minX - start - 8) <= 2)
            } else {
                try #require(history.isHittable)
                #expect((0...30).contains(history.frame.minX - nav.frame.maxX))
            }
        }

        try check(true, false)
        info.click()
        try #require(info.wait(for: \.isEnabled, toEqual: true, timeout: 3))
        if canShowBoth {
            try check(true, true)
            nav.click()
            try #require(nav.wait(for: \.isEnabled, toEqual: true, timeout: 3))
        }
        try check(false, true)
        info.click()
        try #require(info.wait(for: \.isEnabled, toEqual: true, timeout: 3))
        try check(false, false)
        #expect(history.isHittable)
        #expect(search.frame.width < 240)
    }

    @Test func toolbarRestoresHistoryBeforeTitle() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleShowScrollBars", "WhenScrolling"]
        app.launch()
        defer { app.terminate() }
        let window = app.windows.firstMatch
        try #require(window.waitForExistence(timeout: 5))
        let navigator = window.buttons["toggleNavigator"]
        navigator.click()
        try #require(navigator.wait(for: \.isEnabled, toEqual: true, timeout: 3))
        let history = window.buttons["previousLocation"]
        let titles = window.staticTexts.matching(NSPredicate(format: "label == %@ OR value == %@", "notes", "notes"))
        let search = window.searchFields["noteSearch"]
        for width: CGFloat in [740, 625, 520, 625, 740] {
            try resize(window, to: width)
            #expect(titles.count == (width == 740 ? 1 : 0))
            #expect(history.exists == (width != 520))
            #expect(window.buttons["nextLocation"].exists == history.exists)
            #expect(search.isHittable)
            #expect(abs(search.frame.midX - window.frame.midX) <= 2)
            if history.exists {
                #expect(window.buttons["nextLocation"].frame.maxX < search.frame.minX)
            }
        }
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
        try resize(window, to: 860)
        try expectAligned()
        try resize(window, to: 1200)
        try expectAligned()

        let divider = navigator.coordinate(withNormalizedOffset: CGVector(dx: 1, dy: 0.5))
        divider.click(forDuration: 0.2, thenDragTo: divider.withOffset(CGVector(dx: 120, dy: 0)))
        try #require(abs(navigator.frame.width - 400) <= 1)
        try expectAligned()
        try resize(window, to: 1000)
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
        try resize(window, to: 900)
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
        defer { app.terminate() }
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
        try resize(window, to: 1000)
        let screen = try visibleScreen(of: window)

        let note = window.descendants(matching: .any)["noteView"].firstMatch
        try #require(note.waitForExistence(timeout: 3))
        let original = window.frame
        let size = note.frame.size
        try #require(abs(size.width - 800) < 0.01)
        let gutter = scrollerStyle == "Always"
            ? NSScroller.scrollerWidth(for: .regular, scrollerStyle: .legacy) : 0
        for (button, extent) in [(window.buttons["toggleInspector"], 261), (navigator, 281)] {
            if screen.width < size.width + 80 + gutter + CGFloat(extent) {
                #expect(!button.isEnabled)
                continue
            }
            try #require(button.isEnabled)
            button.click()
            try #require(button.wait(for: \.isEnabled, toEqual: true, timeout: 3))
            // Expansion can consume space to the left at the right screen edge.
            let expectedX = max(screen.minX, min(original.minX, screen.maxX - window.frame.width))
            #expect(abs(window.frame.minX - expectedX) <= 1)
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
