import AppKit
import Testing
@testable import notes

@MainActor
@Suite(.serialized)
struct WorkspaceViewControllerTests {
    @Test func inspectorConsumesMarginsBeforeGrowingWindowAndRestoresThemOnClose() throws {
        let fixture = WorkspaceFixture(editorWidth: 1_000, screenWidth: 1_422, animationDuration: 60)
        defer { fixture.window.close() }
        let controller = fixture.controller
        let editor = controller.editorView
        let initialFrame = fixture.window.frame
        #expect(initialFrame.width == 1_281)
        try #require(controller.canToggle(.inspector))
        try #require(controller.toggle(.inspector))
        try #require(controller.isTransitioning)
        #expect(editor.frame.width == 1_000)
        controller.advanceTransition(to: 0.25)
        #expect(fixture.contentWidth == 1_281)
        #expect(abs(editor.frame.width - 959.21875) < 0.01)
        #expect(controller.displayedContentWidth == 1_281)
        controller.advanceTransition(to: 0.5)
        #expect(editor.frame.width == 880)
        #expect(abs(fixture.contentWidth - 1_291.5) < 1)
        controller.advanceTransition(to: 1)
        #expect(fixture.contentWidth == 1_422)
        #expect(editor.frame.width == 880)
        #expect(fixture.window.frame.minX == initialFrame.minX)
        try #require(controller.toggle(.inspector))
        try #require(controller.isTransitioning)
        controller.advanceTransition(to: 0.75)
        #expect(fixture.contentWidth == 1_281)
        #expect(abs(editor.frame.width - 959.21875) < 0.01)
        controller.advanceTransition(to: 1)
        #expect(fixture.window.frame == initialFrame)
        #expect(editor.frame.width == 1_000)
    }

    @Test func navigatorCanOpenAtScreenEdgeWithoutGrowingWindow() throws {
        let fixture = WorkspaceFixture(editorWidth: 1_200, screenWidth: 1_200, animationDuration: 60,
                                       navigatorVisible: false)
        defer { fixture.window.close() }
        let controller = fixture.controller
        let frame = fixture.window.frame
        try #require(controller.toggle(.navigator))
        try #require(controller.isTransitioning)
        controller.advanceTransition(to: 0.5)
        #expect(controller.editorView.frame.minX == 140.5)
        #expect(controller.editorView.frame.width == 1_059.5)
        #expect(controller.displayedContentWidth == 1_200)
        #expect(fixture.window.frame == frame)
        controller.advanceTransition(to: 1)
        #expect(controller.editorView.frame.minX == 281)
        #expect(controller.editorView.frame.width == 919)
        #expect(fixture.window.frame == frame)
        #expect(controller.canToggle(.inspector))
        try #require(controller.toggle(.inspector))
        controller.advanceTransition(to: 0.5)
        #expect(controller.editorView.frame.width == 929)
        #expect(fixture.window.frame == frame)
        controller.advanceTransition(to: 1)
        #expect(!controller.layout.navigatorVisible)
        #expect(controller.layout.inspectorVisible)
        try #require(controller.toggle(.inspector))
        controller.advanceTransition(to: 1)
        #expect(controller.editorView.frame.width == 1_200)
        #expect(fixture.window.frame == frame)
    }

    private func findScrollView(in view: NSView) -> NSScrollView? {
        if let scroll = view as? NSScrollView { return scroll }
        for child in view.subviews {
            if let scroll = findScrollView(in: child) { return scroll }
        }
        return nil
    }

    private func makeReadingWindow(_ controller: WorkspaceViewController) -> NSWindow {
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: controller.layout.contentWidth, height: 600),
                              styleMask: [.titled, .resizable], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentViewController = controller
        window.orderFront(nil)
        window.layoutIfNeeded()
        controller.editorView.layoutSubtreeIfNeeded()
        return window
    }

    @Test func renderedNoteKeepsSelectionAndScrollAcrossPaneChanges() async throws {
        let controller = WorkspaceViewController(animationDuration: 0) { _ in
            NSRect(x: 0, y: 0, width: 1800, height: 1200)
        }
        let window = makeReadingWindow(controller)
        defer { window.close() }
        let scroll = try #require(findScrollView(in: controller.editorView))
        let document = try #require(scroll.documentView)
        // Hit the first line of the real SwiftUI Text, without relying on
        // SwiftUI's private view classes or changing the system clipboard.
        let location = document.convert(NSPoint(x: (document.bounds.width - 800) / 2 + 50, y: 40), to: nil)
        let text = try #require(window.contentView?.hitTest(location))
        try #require(window.makeFirstResponder(text))
        let range = NSRange(location: 2, length: 6)
        text.setAccessibilitySelectedTextRange(range)
        let selected = try #require(text.accessibilitySelectedText())
        try #require(!selected.isEmpty)
        scroll.contentView.scroll(to: NSPoint(x: 0, y: 300))
        try #require(scroll.contentView.bounds.minY == 300)
        for pane in [WorkspacePane.inspector, .navigator, .inspector, .navigator] {
            try #require(controller.toggle(pane))
            await Task.yield()
            window.layoutIfNeeded()
            controller.editorView.layoutSubtreeIfNeeded()
            #expect(text.window === window)
            #expect(text.accessibilitySelectedTextRange() == range)
            #expect(text.accessibilitySelectedText() == selected)
            #expect(scroll.contentView.bounds.minY == 300)
        }
    }

    private func setStyle(_ style: NSScroller.Style, on scroll: NSScrollView,
                          in controller: WorkspaceViewController) async throws {
        scroll.scrollerStyle = style
        scroll.hasVerticalScroller = true
        scroll.tile()
        for _ in 0..<50 {
            try await Task.sleep(for: .milliseconds(10))
            if controller.layout.scrollerWidth == scroll.bounds.width - scroll.contentSize.width { break }
        }
        let gutter = scroll.bounds.width - scroll.contentSize.width
        try #require(style == .legacy ? gutter > 0 : gutter == 0)
        try #require(controller.layout.scrollerWidth == gutter)
    }

    @Test func scrollerChangeDuringDividerDragUpdatesSnapshot() async throws {
        let controller = WorkspaceViewController(animationDuration: 0)
        let window = makeReadingWindow(controller)
        defer { window.close() }
        let scroll = try #require(findScrollView(in: controller.editorView))
        // Drive a divider gesture across a real clip-view gutter change.
        try await setStyle(.overlay, on: scroll, in: controller)
        let point = NSPoint(x: controller.navigatorExtent - 1, y: 300)
        let divider = try #require(controller.view.hitTest(point) as? WorkspaceDivider)
        let drag = DividerDrag()
        drag.phase = .began
        divider.onDrag?(drag)
        try await setStyle(.legacy, on: scroll, in: controller)
        drag.offset = 10
        drag.phase = .ended
        divider.onDrag?(drag)
        #expect(controller.layout.scrollerWidth == scroll.bounds.width - scroll.contentSize.width)
    }

    @Test func fullScreenGutterChangePreservesWindowAndRestoresPanes() async throws {
        let layout = WorkspaceLayout(editorWidth: 658, inspectorVisible: true)
        let controller = WorkspaceViewController(layout: layout, animationDuration: 0)
        let window = makeReadingWindow(controller)
        defer { window.close() }
        let scroll = try #require(findScrollView(in: controller.editorView))
        try await setStyle(.overlay, on: scroll, in: controller)
        let center = NotificationCenter.default
        center.post(name: NSWindow.willEnterFullScreenNotification, object: window)
        window.setContentSize(NSSize(width: 1024, height: 600))
        center.post(name: NSWindow.didEnterFullScreenNotification, object: window)
        try #require(controller.layout.inspectorVisible)
        try await setStyle(.legacy, on: scroll, in: controller)
        #expect(!controller.layout.inspectorVisible)
        #expect(controller.layout.navigatorVisible)
        #expect(controller.layout.contentWidth == 1024)
        #expect(window.contentMinSize.width <= 1024)
        try #require(controller.toggle(.navigator))
        #expect(window.frame.width == 1024)
        center.post(name: NSWindow.willExitFullScreenNotification, object: window)
        window.setContentSize(NSSize(width: 1200, height: 600))
        center.post(name: NSWindow.didExitFullScreenNotification, object: window)
        #expect(controller.layout.navigatorVisible)
        #expect(controller.layout.inspectorVisible)
        #expect(controller.layout.contentWidth == 1200)
    }

    @Test func changingScrollerStyleKeepsActualViewportAndScrollPositionDuringAnimation() async throws {
        let controller = WorkspaceViewController(layout: WorkspaceLayout(editorWidth: 1000),
                                                 animationDuration: 60, reduceMotion: false) { _ in
            NSRect(x: 0, y: 0, width: 1800, height: 1200)
        }
        let window = makeReadingWindow(controller)
        defer { window.close() }
        let scroll = try #require(findScrollView(in: controller.editorView))
        for style in [NSScroller.Style.legacy, .overlay] {
            try await setStyle(style, on: scroll, in: controller)
            let initial = window.frame
            scroll.contentView.scroll(to: NSPoint(x: 0, y: 300))
            try #require(scroll.contentView.bounds.minY == 300)
            for _ in 0..<2 {
                try #require(controller.toggle(.inspector))
                try #require(controller.isTransitioning)
                for progress in [0.0, 0.25, 0.5, 0.75, 1.0] {
                    controller.advanceTransition(to: progress)
                    window.layoutIfNeeded()
                    controller.editorView.layoutSubtreeIfNeeded()
                    #expect(scroll.contentSize.width >= 880)
                    #expect(scroll.contentView.bounds.minY == 300)
                }
            }
            #expect(window.frame == initial)
        }
    }

    @Test func sidebarCyclePreservesEditorScrollAndSelection() throws {
        let editor = NSViewController()
        let scroll = NSScrollView()
        let text = NSTextView(frame: NSRect(x: 0, y: 0, width: 600, height: 6_000))
        text.string = String(repeating: "正文内容\n", count: 500)
        scroll.documentView = text
        editor.view = scroll
        let controller = WorkspaceViewController(layout: WorkspaceLayout(editorWidth: 600),
                                                  editor: editor, animationDuration: 0) { _ in
            NSRect(x: 0, y: 0, width: 1_800, height: 1_200)
        }
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 881, height: 600),
                              styleMask: [.titled, .resizable], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        defer { window.close() }
        window.contentViewController = controller
        window.layoutIfNeeded()
        window.displayIfNeeded()
        let selection = NSRange(location: 110, length: 4)
        text.setSelectedRange(selection)
        scroll.contentView.scroll(to: NSPoint(x: 0, y: 300))
        window.displayIfNeeded()
        let offset = scroll.contentView.bounds.minY
        try #require(offset > 0)
        for pane in [WorkspacePane.navigator, .inspector, .navigator, .inspector] {
            #expect(controller.toggle(pane))
            #expect(controller.editorView === scroll)
            #expect(scroll.contentView.bounds.minY == offset)
            #expect(text.selectedRange() == selection)
        }
    }

    @Test func reattachingWorkspaceUsesNewWindowAndKeepsOtherWindowsIndependent() {
        let first = WorkspaceFixture(editorWidth: 600)
        let second = WorkspaceFixture(editorWidth: 480)
        defer { second.window.close() }
        let originalFrame = second.window.frame
        let controller = first.controller
        #expect(controller.toggle(.inspector))
        first.window.contentViewController = nil
        first.window.close()

        let replacement = NSWindow(contentRect: NSRect(x: 20, y: 80, width: 1_100, height: 600),
                                   styleMask: [.titled, .resizable], backing: .buffered, defer: false)
        replacement.isReleasedWhenClosed = false
        defer { replacement.close() }
        replacement.contentViewController = controller
        replacement.setContentSize(NSSize(width: 1_100, height: 600))
        #expect(controller.editorView.frame.width == 558)
        #expect(controller.toggle(.inspector))
        #expect(replacement.frame.width == 839)
        #expect(second.window.frame == originalFrame)
        #expect(second.controller.editorView.frame.width == 480)
        #expect(!second.controller.layout.inspectorVisible)
    }

    @Test(arguments: [480.0, 1140.0])
    func refusedWindowExpansionRollsBackAndReportsFailure(editorWidth: Double) {
        final class FixedWidthWindow: NSWindow {
            override func setFrame(_ frame: NSRect, display: Bool, animate: Bool) {
                guard frame.width <= self.frame.width else { return }
                super.setFrame(frame, display: display, animate: animate)
            }
        }
        let initial = WorkspaceLayout(editorWidth: editorWidth)
        let editor = NSViewController()
        editor.view = NSView()
        let window = FixedWidthWindow(contentRect: NSRect(x: 0, y: 0, width: initial.contentWidth, height: 600),
                                      styleMask: [.titled, .resizable], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        defer { window.close() }
        let controller = WorkspaceViewController(layout: initial, editor: editor,
                                                  animationDuration: 0) { _ in
            NSRect(x: 0, y: 0, width: 1_800, height: 1_200)
        }
        window.contentViewController = controller
        #expect(!controller.toggle(.inspector))
        #expect(!controller.layout.inspectorVisible)
        #expect(window.contentMinSize.width == initial.minimumContentWidth)
        #expect(controller.editorView.frame.width == initial.editorWidth)
        #expect(controller.canToggle(.navigator))
    }

    @Test func reduceMotionSkipsTimerAndDoesNotLockWindow() throws {
        let fixture = WorkspaceFixture(editorWidth: 1000, animationDuration: 60, reduceMotion: true)
        defer { fixture.window.close() }
        try #require(fixture.controller.toggle(.inspector))
        #expect(!fixture.controller.isTransitioning)
        #expect(fixture.window.isMovable)
        #expect(fixture.window.styleMask.contains(.resizable))
        #expect(fixture.window.frame.width == 1422)
    }

    @Test func animationLocksOnlyItsWindowAndRestoresOriginalPermissions() throws {
        let fixture = WorkspaceFixture(editorWidth: 1000, animationDuration: 60)
        let other = WorkspaceFixture(editorWidth: 600)
        let window = fixture.window
        let controller = fixture.controller
        defer { window.close(); other.window.close() }
        let initialMask = window.styleMask
        try #require(controller.toggle(.inspector))
        try #require(controller.isTransitioning)
        controller.advanceTransition(to: 0.5)
        #expect(!window.isMovable)
        #expect(!window.styleMask.contains(.resizable))
        #expect(other.window.isMovable)
        #expect(other.window.styleMask.contains(.resizable))
        controller.advanceTransition(to: 1)
        #expect(window.styleMask == initialMask)
        #expect(window.isMovable)
        window.isMovable = false
        window.styleMask.remove(.resizable)
        try #require(controller.toggle(.inspector))
        controller.advanceTransition(to: 1)
        #expect(!window.isMovable)
        #expect(!window.styleMask.contains(.resizable))
    }

    @Test func closingWindowDuringAnimationRestoresInteractionAndStopsTimer() throws {
        let fixture = WorkspaceFixture(editorWidth: 600, animationDuration: 60)
        let controller = fixture.controller
        let original = controller.layout
        try #require(controller.toggle(.inspector))
        controller.advanceTransition(to: 0.5)
        fixture.window.close()
        #expect(!controller.isTransitioning)
        #expect(controller.layout == original)
        #expect(fixture.window.styleMask.contains(.resizable))
        #expect(fixture.window.isMovable)
    }

    @Test func unsafeExpansionRespectsExternalMoveAndResize() throws {
        let fixture = WorkspaceFixture(editorWidth: 480, screenWidth: 1200, animationDuration: 60)
        defer { fixture.window.close() }
        let controller = fixture.controller
        try #require(controller.toggle(.inspector))
        controller.advanceTransition(to: 0.25)
        fixture.window.setFrame(NSRect(x: 300, y: 100, width: 850, height: 600), display: false)
        controller.advanceTransition(to: 1)
        #expect(!controller.isTransitioning)
        #expect(!controller.layout.inspectorVisible)
        #expect(fixture.contentWidth == 850)
        #expect(controller.layout.contentWidth == fixture.contentWidth)
        #expect(controller.editorView.frame.width == 569)
    }

    @Test(arguments: [WorkspacePane.navigator, .inspector])
    func closingAfterWideningBothPanesStartsAtCurrentFrame(pane: WorkspacePane) throws {
        let fixture = WorkspaceFixture(editorWidth: 1000, animationDuration: 60, navigatorVisible: false)
        defer { fixture.window.close() }
        let controller = fixture.controller
        for side in [WorkspacePane.navigator, .inspector] {
            try #require(controller.toggle(side))
            controller.advanceTransition(to: 1)
        }
        fixture.window.setContentSize(NSSize(width: 1622, height: 600))
        let initial = controller.layout
        let frame = fixture.window.frame
        try #require(initial.editorWidth == 1080)
        try #require(controller.toggle(pane))
        controller.advanceTransition(to: 0)
        #expect(fixture.window.frame == frame)
        for progress in [0.25, 0.5, 0.75, 1] {
            controller.advanceTransition(to: progress)
            #expect(controller.editorView.frame.width == initial.editorWidth)
        }
        #expect(fixture.contentWidth == initial.editorWidth + controller.layout.sidebarsWidth)
        try #require(controller.toggle(pane == .navigator ? .inspector : .navigator))
        controller.advanceTransition(to: 1)
        #expect(fixture.contentWidth == 1200)
    }

    @Test func screenChangeDuringAnimationCancelsUnsafeExpansion() throws {
        let fixture = WorkspaceFixture(editorWidth: 480, screenWidth: 1200, animationDuration: 60)
        let window = fixture.window
        let controller = fixture.controller
        defer { window.close() }
        let original = controller.layout
        try #require(controller.toggle(.inspector))
        controller.advanceTransition(to: 0.25)
        window.setFrameOrigin(NSPoint(x: 300, y: 100))
        controller.advanceTransition(to: 1)
        #expect(controller.layout == original)
        #expect(!controller.isTransitioning)
        #expect(window.frame.width == 761)
        #expect(window.frame.minX == 300)
        #expect(window.isMovable)
        #expect(window.styleMask.contains(.resizable))
    }

    @Test func detachingMidAnimationDoesNotCompleteAgainstOldWindow() throws {
        let fixture = WorkspaceFixture(editorWidth: 1000, animationDuration: 60)
        let old = fixture.window
        let controller = fixture.controller
        let initial = controller.layout
        defer { old.close() }
        try #require(controller.toggle(.inspector))
        controller.advanceTransition(to: 0.75)
        let partial = old.frame
        old.contentViewController = nil
        #expect(!controller.isTransitioning)
        #expect(old.frame == partial)
        #expect(old.isMovable)
        #expect(old.styleMask.contains(.resizable))
        let replacement = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1281, height: 600),
                                   styleMask: [.titled, .resizable], backing: .buffered, defer: false)
        replacement.isReleasedWhenClosed = false
        defer { replacement.close() }
        replacement.contentViewController = controller
        #expect(controller.layout == initial)
        #expect(controller.editorView.frame.width == 1000)
        #expect(replacement.frame.width == 1281)
    }

    @Test func toolbarPaneBackgroundsCoverBothFullScreenTransitions() {
        let fixture = WorkspaceFixture(editorWidth: 1_000)
        let controller = fixture.controller
        let window = fixture.window
        defer { window.close() }
        let center = NotificationCenter.default

        #expect(!controller.showsToolbarPaneBackgrounds)
        center.post(name: NSWindow.willEnterFullScreenNotification, object: window)
        #expect(controller.showsToolbarPaneBackgrounds)
        #expect(controller.layout.fullScreenNoteWidth == nil)
        center.post(name: NSWindow.didEnterFullScreenNotification, object: window)
        #expect(controller.showsToolbarPaneBackgrounds)
        center.post(name: NSWindow.willExitFullScreenNotification, object: window)
        #expect(controller.showsToolbarPaneBackgrounds)
        #expect(controller.layout.fullScreenNoteWidth == nil)
        center.post(name: NSWindow.didExitFullScreenNotification, object: window)
        #expect(!controller.showsToolbarPaneBackgrounds)
    }

    @Test func fullScreenUsesOnlyAvailableMarginsAndRestoresWindowedLayout() throws {
        let fixture = WorkspaceFixture(editorWidth: 1200, navigatorVisible: false)
        let controller = fixture.controller
        let window = fixture.window
        defer { window.close() }
        try #require(controller.toggle(.navigator))
        let original = controller.layout
        let center = NotificationCenter.default
        center.post(name: NSWindow.willEnterFullScreenNotification, object: window)
        window.setContentSize(NSSize(width: 1422, height: 700))
        center.post(name: NSWindow.didEnterFullScreenNotification, object: window)
        let frame = window.frame
        try #require(controller.toggle(.inspector))
        #expect(controller.layout.editorWidth == 880)
        #expect(window.frame == frame)
        try #require(controller.toggle(.inspector))
        window.setContentSize(NSSize(width: 1421, height: 700))
        try #require(controller.toggle(.inspector))
        #expect(controller.layout.inspectorVisible)
        #expect(!controller.layout.navigatorVisible)
        #expect(controller.layout.noteWidth == 800)
        #expect(window.frame.width == 1421)
        try #require(controller.toggle(.navigator))
        #expect(controller.layout.navigatorVisible)
        #expect(!controller.layout.inspectorVisible)
        #expect(controller.layout.noteWidth == 800)
        #expect(window.frame.width == 1421)
        center.post(name: NSWindow.willExitFullScreenNotification, object: window)
        window.setContentSize(NSSize(width: 1200, height: 600))
        center.post(name: NSWindow.didExitFullScreenNotification, object: window)
        #expect(controller.layout == original)
        try #require(controller.toggle(.navigator))
        #expect(window.frame.width == 1200)
    }

    @Test func systemChangesToWindowDuringAnimationSurviveSubsequentFrames() {
        let fixture = WorkspaceFixture(editorWidth: 600, animationDuration: 60)
        let window = fixture.window
        let controller = fixture.controller
        defer { window.close() }
        window.setFrameOrigin(NSPoint(x: 50, y: 100))
        #expect(controller.toggle(.inspector))
        controller.advanceTransition(to: 0.4)
        var moved = window.frame.offsetBy(dx: 50, dy: 50)
        moved.size.height += 40
        window.setFrame(moved, display: false)
        controller.advanceTransition(to: 1)
        #expect(window.frame.origin == moved.origin)
        #expect(window.frame.height == moved.height)
        #expect(window.frame.width == 1_142)
        #expect(controller.editorView.frame.width == 600)

        #expect(controller.toggle(.navigator))
        controller.advanceTransition(to: 0.5)
        window.setContentSize(NSSize(width: 900, height: 600))
        controller.advanceTransition(to: 1)
        #expect(!controller.isTransitioning)
        #expect(window.frame.width == 900)
        #expect(controller.editorView.frame.width == 639)
    }

    @Test func changingScreenSpaceLimitsExpansionButAlwaysAllowsCollapse() {
        @MainActor final class Display { var width: CGFloat = 1_800 }
        let display = Display()
        let controller = WorkspaceViewController(layout: WorkspaceLayout(editorWidth: 480),
                                                  animationDuration: 0) { _ in
            NSRect(x: 0, y: 0, width: display.width, height: 1_200)
        }
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 761, height: 600),
                              styleMask: [.titled, .resizable], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        defer { window.close() }
        window.contentViewController = controller
        display.width = 700
        NotificationCenter.default.post(name: NSApplication.didChangeScreenParametersNotification, object: NSApp)
        #expect(!controller.canToggle(.inspector))
        #expect(!controller.toggle(.inspector))
        display.width = 1_800
        NotificationCenter.default.post(name: NSWindow.didChangeScreenNotification, object: window)
        #expect(controller.toggle(.inspector))
        display.width = 700
        NotificationCenter.default.post(name: NSWindow.didChangeScreenNotification, object: window)
        #expect(controller.canToggle(.navigator))
        #expect(controller.canToggle(.inspector))
        #expect(controller.toggle(.navigator))
        #expect(window.frame.minX == 0)
        #expect(controller.toggle(.inspector))
        #expect(window.frame.width == 480)
        #expect(controller.editorView.frame.width == 480)
    }

    @Test func resizingAfterDetachedToggleUsesActualWindowWidth() {
        let controller = WorkspaceViewController(animationDuration: 0)
        #expect(controller.toggle(.navigator))
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 800, height: 600),
                              styleMask: [.titled, .resizable], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        defer { window.close() }
        window.contentViewController = controller
        for width: CGFloat in [800, 1_000, 1_200] {
            window.setContentSize(NSSize(width: width, height: 600))
            #expect(controller.editorView.frame.width == width)
        }
    }

    @Test func animatedPaneTransitionsKeepLeftEdgeAndEditorWidthAtEveryFrame() {
        let fixture = WorkspaceFixture(editorWidth: 480, animationDuration: 60)
        defer { fixture.window.close() }
        fixture.window.setFrameOrigin(NSPoint(x: 500, y: 100))
        let editor = fixture.controller.editorView
        fixture.probe.widthChanges.removeAll()

        for pane in [WorkspacePane.navigator, .inspector, .navigator, .inspector] {
            let originalWidth = fixture.contentWidth
            let leftEdge = fixture.window.frame.minX
            let originalEditorX = fixture.window.frame.minX + editor.frame.minX
            #expect(fixture.controller.toggle(pane))
            #expect(fixture.controller.isTransitioning)
            #expect(!fixture.controller.canToggle(.navigator))
            #expect(!fixture.controller.canToggle(.inspector))
            #expect(!fixture.controller.toggle(pane))
            let targetWidth = fixture.controller.layout.contentWidth
            for progress in [0.1, 0.25, 0.5, 0.75, 0.9] {
                fixture.controller.advanceTransition(to: progress)
                let eased = progress * progress * (3 - 2 * progress)
                let expected = originalWidth + (targetWidth - originalWidth) * eased
                #expect(abs(fixture.contentWidth - expected) < 1)
                #expect(editor.frame.width == 480)
                #expect(editor.frame.minX == fixture.controller.navigatorExtent)
                #expect(fixture.controller.editorView === editor)
                #expect(fixture.window.contentMinSize.width <= fixture.contentWidth)
                #expect(fixture.window.frame.minX == leftEdge)
                let shift = pane == .navigator ? expected - originalWidth : 0
                let editorX = fixture.window.frame.minX + editor.frame.minX
                #expect(abs(editorX - originalEditorX - shift) < 1)
            }
            fixture.controller.advanceTransition(to: 1)
            #expect(!fixture.controller.isTransitioning)
            #expect(fixture.window.frame.minX == leftEdge)
            let finalShift = pane == .navigator ? fixture.contentWidth - originalWidth : 0
            #expect(fixture.window.frame.minX + editor.frame.minX == originalEditorX + finalShift)
            #expect(fixture.contentWidth == fixture.controller.layout.contentWidth)
            #expect(fixture.window.contentMinSize.width == fixture.controller.layout.minimumContentWidth)
        }
        #expect(fixture.probe.widthChanges.isEmpty)
    }

    @Test func sidebarCyclesResizeWindowWithoutResizingOrReplacingEditor() {
        let fixture = WorkspaceFixture(editorWidth: 600)
        defer { fixture.window.close() }
        let editor = fixture.controller.editorView
        let originalWindowWidth = fixture.contentWidth
        fixture.probe.widthChanges.removeAll()

        for _ in 0..<5 {
            #expect(fixture.controller.toggle(.inspector))
            #expect(fixture.contentWidth == originalWindowWidth + 261)
            #expect(fixture.controller.toggle(.navigator))
            #expect(fixture.contentWidth == originalWindowWidth + 261 - 281)
            #expect(fixture.controller.toggle(.inspector))
            #expect(fixture.contentWidth == originalWindowWidth - 281)
            #expect(fixture.controller.toggle(.navigator))
            #expect(fixture.contentWidth == originalWindowWidth)
            #expect(fixture.controller.editorView === editor)
            #expect(editor.frame.width == 600)
        }

        // Records actual native view width changes, including intermediate ones.
        #expect(fixture.probe.widthChanges.isEmpty)
        #expect(fixture.controller.layout.navigatorWidth == 280)
        #expect(fixture.controller.layout.inspectorWidth == 260)
    }

    @Test func minimumEditorWidthSurvivesBothPaneTransitions() {
        let fixture = WorkspaceFixture(editorWidth: 480)
        defer { fixture.window.close() }
        fixture.probe.widthChanges.removeAll()

        for pane in [WorkspacePane.navigator, .inspector, .navigator, .inspector] {
            #expect(fixture.controller.toggle(pane))
            #expect(fixture.controller.editorView.frame.width == 480)
            #expect(fixture.contentWidth == fixture.controller.layout.contentWidth)
        }
        #expect(fixture.probe.widthChanges.isEmpty)
    }

    @Test func manualWindowResizeSetsNewWidthThenSidebarTogglesPreserveIt() {
        let fixture = WorkspaceFixture(editorWidth: 600)
        defer { fixture.window.close() }
        fixture.window.setContentSize(NSSize(width: fixture.contentWidth + 80, height: 600))
        #expect(fixture.controller.editorView.frame.width == 680)
        #expect(fixture.controller.layout.editorWidth == 680)
        fixture.probe.widthChanges.removeAll()

        #expect(fixture.controller.toggle(.inspector))
        #expect(fixture.controller.toggle(.inspector))
        #expect(fixture.controller.editorView.frame.width == 680)
        #expect(fixture.probe.widthChanges.isEmpty)
    }

    @Test func resizingFromLeftEdgeRefreshesToggleWithoutAnotherMove() {
        let fixture = WorkspaceFixture(editorWidth: 535, screenWidth: 1470)
        defer { fixture.window.close() }
        let window = fixture.window
        window.setFrameOrigin(NSPoint(x: 86, y: 100))
        var frame = window.frame
        frame.origin.x = 16
        frame.size.width = 886
        window.setFrame(frame, display: true)
        window.setContentSize(NSSize(width: 1161, height: 600))
        #expect(fixture.controller.canToggle(.inspector))
    }

    @Test func inspectorUsesMarginsThenExpandsOnBothSidesAndRestoresPosition() throws {
        let fixture = WorkspaceFixture(editorWidth: 954, screenWidth: 1470, animationDuration: 60)
        let window = fixture.window
        let controller = fixture.controller
        defer { window.close() }
        window.setFrameOrigin(NSPoint(x: 129, y: 100))
        let initial = window.frame
        try #require(controller.toggle(.inspector))
        controller.advanceTransition(to: 0.25)
        #expect(window.frame == initial)
        for progress in [0.5, 0.75, 1.0] {
            controller.advanceTransition(to: progress)
            #expect(window.frame.maxX <= 1470)
            #expect(window.frame.minX < initial.minX)
            #expect(controller.editorView.frame.width == 880)
        }
        #expect(window.frame.minX == 48)
        #expect(window.frame.width == 1422)
        try #require(controller.toggle(.inspector))
        controller.advanceTransition(to: 1)
        #expect(window.frame == initial)
        #expect(controller.editorView.frame.width == 954)
    }

    @Test func manualMoveOverridesRestorationAfterLeftExpansion() throws {
        let fixture = WorkspaceFixture(editorWidth: 480, screenWidth: 1200)
        let window = fixture.window
        let controller = fixture.controller
        defer { window.close() }
        window.setFrameOrigin(NSPoint(x: 400, y: 100))
        try #require(controller.toggle(.inspector))
        #expect(window.frame.minX == 178)
        #expect(window.frame.maxX == 1200)
        window.setFrameOrigin(NSPoint(x: 90, y: 120))
        try #require(controller.toggle(.inspector))
        #expect(window.frame.origin == NSPoint(x: 90, y: 120))
        #expect(window.frame.width == 761)
    }

    @Test func multipleLeftExpansionsRestoreTheOriginalAnchorInEitherOrder() throws {
        for first in [WorkspacePane.navigator, .inspector] {
            let fixture = WorkspaceFixture(editorWidth: 480, screenWidth: 1200, navigatorVisible: false)
            let window = fixture.window
            defer { window.close() }
            window.setFrameOrigin(NSPoint(x: 600, y: 100))
            let initial = window.frame
            let controller = fixture.controller
            try #require(controller.toggle(.navigator))
            #expect(window.frame.minX == 439)
            try #require(controller.toggle(.inspector))
            #expect(window.frame.minX == 178)
            try #require(controller.toggle(first))
            #expect(window.frame.maxX == 1200)
            try #require(controller.toggle(first == .navigator ? .inspector : .navigator))
            #expect(window.frame == initial)
        }
    }

    @Test func narrowDisplaySwapsPanesInOneAnimationWithoutReflow() throws {
        let fixture = WorkspaceFixture(editorWidth: 480, screenWidth: 900, animationDuration: 60)
        defer { fixture.window.close() }
        let controller = fixture.controller
        let original = controller.layout
        let frame = fixture.window.frame
        fixture.probe.widthChanges.removeAll()
        #expect(controller.toggleHelp(.inspector) == "显示检查器并收起导航器")
        for pane in [WorkspacePane.inspector, .navigator] {
            try #require(controller.toggle(pane))
            for progress in [0.1, 0.5, 0.9, 1.0] {
                controller.advanceTransition(to: progress)
                #expect(controller.editorView.frame.width == 480)
                #expect(fixture.window.frame.width <= 761)
            }
            #expect(controller.layout.isVisible(pane))
            #expect(controller.layout.navigatorVisible != controller.layout.inspectorVisible)
        }
        #expect(controller.layout == original)
        #expect(fixture.window.frame == frame)
        #expect(fixture.probe.widthChanges.isEmpty)
    }

    @Test func singlePaneThatCannotFitLeavesNoteAndWindowUnchanged() {
        let fixture = WorkspaceFixture(editorWidth: 480, screenWidth: 700, navigatorVisible: false)
        defer { fixture.window.close() }
        let frame = fixture.window.frame
        #expect(!fixture.controller.canToggle(.inspector))
        #expect(!fixture.controller.toggle(.inspector))
        #expect(fixture.window.frame == frame)
        #expect(fixture.controller.editorView.frame.width == 480)
    }

    @Test func dividerDraggingKeepsWindowWidthAndRespectsEditorMinimum() {
        var layout = WorkspaceLayout(editorWidth: 600, inspectorVisible: true)
        let originalWidth = layout.contentWidth
        layout.resizePane(.navigator, translation: 1_000)
        #expect(layout.navigatorWidth == 400)
        #expect(layout.editorWidth == 480)
        #expect(layout.contentWidth == originalWidth)

        layout.resizePane(.inspector, translation: -1_000)
        #expect(layout.editorWidth >= 480)
        #expect(layout.contentWidth == originalWidth)
    }

    @Test func dividerHasUsableDragTarget() {
        let fixture = WorkspaceFixture(editorWidth: 600)
        defer { fixture.window.close() }
        let target = fixture.controller.view.hitTest(NSPoint(x: 280, y: 300))
        #expect(target?.gestureRecognizers.contains { $0 is NSPanGestureRecognizer } == true)
        #expect(target?.acceptsFirstMouse(for: nil) == true)
    }

    @Test(arguments: [WorkspacePane.navigator, .inspector], [10.0, 10.25, 10.5, 10.75])
    func hidingPaneAfterDividerDragKeepsItHidden(pane: WorkspacePane, distance: Double) throws {
        let fixture = WorkspaceFixture(editorWidth: 600, animationDuration: 60)
        defer { fixture.window.close() }
        let controller = fixture.controller
        if pane == .inspector {
            try #require(controller.toggle(.inspector))
            controller.advanceTransition(to: 1)
        }
        let x = pane == .navigator ? controller.navigatorExtent - 1 : controller.editorView.frame.maxX
        let divider = try #require(controller.view.hitTest(NSPoint(x: x, y: 300)) as? WorkspaceDivider)
        let drag = DividerDrag()
        drag.phase = .began
        divider.onDrag?(drag)
        drag.offset = pane == .navigator ? distance : -distance
        drag.phase = .changed
        divider.onDrag?(drag)
        drag.phase = .ended
        divider.onDrag?(drag)
        let resized = controller.layout
        let originalFrame = fixture.window.frame
        let editorWidth = controller.editorView.frame.width
        // Repeated cycles catch rounding carried from one transition to the next.
        for _ in 0..<3 {
            try #require(controller.toggle(pane))
            for progress in [0.0, 0.25, 0.5, 0.75, 1] { controller.advanceTransition(to: progress) }
            // AppKit may round the hidden window up. A height-only resize must
            // not turn that rounding difference into a manual width adjustment.
            var taller = fixture.window.frame
            taller.size.height += 5
            fixture.window.setFrame(taller, display: false)
            #expect(!controller.layout.isVisible(pane))
            #expect(!controller.isTransitioning)
            #expect(abs(fixture.contentWidth - controller.layout.contentWidth) <= 1)
            #expect(controller.editorView.frame.width == editorWidth)
            try #require(controller.toggle(pane))
            for progress in [0.0, 0.25, 0.5, 0.75, 1] { controller.advanceTransition(to: progress) }
            #expect(controller.layout == resized)
            #expect(fixture.window.frame.width == originalFrame.width)
            #expect(fixture.window.frame.origin == originalFrame.origin)
        }
    }

    @Test func paneBackgroundsExtendThroughTitlebarWhileEditorStaysBelowIt() throws {
        let fixture = WorkspaceFixture(editorWidth: 600)
        defer { fixture.window.close() }
        let container = fixture.controller.view
        let navigator = try #require(container.subviews.first { $0.accessibilityIdentifier() == "navigator" })

        #expect(fixture.window.styleMask.contains(.fullSizeContentView))
        #expect(fixture.window.titlebarAppearsTransparent)
        #expect(navigator.frame.minY == 0)
        #expect(navigator.frame.height == container.bounds.height)

        let contentArea = container.convert(fixture.window.contentLayoutRect, from: nil)
        #expect(fixture.controller.editorView.frame.minY == contentArea.minY)
        #expect(fixture.controller.editorView.frame.height == contentArea.height)

        #expect(fixture.controller.toggle(.inspector))
        let inspector = try #require(container.subviews.first { $0.accessibilityIdentifier() == "inspector" })
        #expect(inspector.frame.minY == 0)
        #expect(inspector.frame.height == container.bounds.height)
        #expect(fixture.controller.editorView.frame.width == 600)
    }
}

@MainActor
private final class DividerDrag: NSPanGestureRecognizer {
    var phase: NSGestureRecognizer.State = .possible
    var offset: CGFloat = 0
    override var state: NSGestureRecognizer.State {
        get { phase }
        set { phase = newValue }
    }
    override func translation(in view: NSView?) -> NSPoint { NSPoint(x: offset, y: 0) }
}

@MainActor
private final class WorkspaceFixture {
    let probe = WidthRecordingView()
    let controller: WorkspaceViewController
    let window: NSWindow

    var contentWidth: CGFloat { window.contentRect(forFrameRect: window.frame).width }

    init(editorWidth: CGFloat, screenWidth: CGFloat = 3_000, animationDuration: TimeInterval = 0,
         navigatorVisible: Bool = true, reduceMotion: Bool = false) {
        let editor = NSViewController()
        editor.view = probe
        let layout = WorkspaceLayout(editorWidth: editorWidth, navigatorVisible: navigatorVisible)
        controller = WorkspaceViewController(layout: layout, editor: editor, animationDuration: animationDuration,
                                             reduceMotion: reduceMotion) { _ in
            NSRect(x: 0, y: 0, width: screenWidth, height: 2_000)
        }
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: layout.contentWidth, height: 600),
                          styleMask: [.titled, .resizable], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentViewController = controller
        controller.view.layoutSubtreeIfNeeded()
    }
}

@MainActor
private final class WidthRecordingView: NSView {
    var widthChanges: [CGFloat] = []

    override func setFrameSize(_ newSize: NSSize) {
        if newSize.width != frame.width { widthChanges.append(newSize.width) }
        super.setFrameSize(newSize)
    }
}
