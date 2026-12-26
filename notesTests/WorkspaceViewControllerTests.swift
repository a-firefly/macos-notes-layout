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
        if controller.isTransitioning {
            #expect(editor.frame.width == 1_000)
            controller.advanceTransition(to: 0.25)
            #expect(fixture.contentWidth == 1_281)
            #expect(abs(editor.frame.width - 959.21875) < 0.01)
            #expect(controller.displayedContentWidth == 1_281)
            controller.advanceTransition(to: 0.5)
            #expect(editor.frame.width == 880)
            #expect(abs(fixture.contentWidth - 1_291.5) < 1)
            controller.advanceTransition(to: 1)
        }
        #expect(fixture.contentWidth == 1_422)
        #expect(editor.frame.width == 880)
        #expect(fixture.window.frame.minX == initialFrame.minX)
        try #require(controller.toggle(.inspector))
        if controller.isTransitioning {
            controller.advanceTransition(to: 0.75)
            #expect(fixture.contentWidth == 1_281)
            #expect(abs(editor.frame.width - 959.21875) < 0.01)
            controller.advanceTransition(to: 1)
        }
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
        if controller.isTransitioning {
            controller.advanceTransition(to: 0.5)
            #expect(controller.editorView.frame.minX == 140.5)
            #expect(controller.editorView.frame.width == 1_059.5)
            #expect(controller.displayedContentWidth == 1_200)
            #expect(fixture.window.frame == frame)
            controller.advanceTransition(to: 1)
        }
        #expect(controller.editorView.frame.minX == 281)
        #expect(controller.editorView.frame.width == 919)
        #expect(fixture.window.frame == frame)
        #expect(!controller.canToggle(.inspector))
        try #require(controller.toggle(.navigator))
        controller.advanceTransition(to: 1)
        #expect(controller.editorView.frame.width == 1_200)
        #expect(fixture.window.frame == frame)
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

    @Test func refusedWindowExpansionRollsBackAndReportsFailure() {
        final class FixedWidthWindow: NSWindow {
            override func setFrame(_ frame: NSRect, display: Bool, animate: Bool) {
                guard frame.width <= self.frame.width else { return }
                super.setFrame(frame, display: display, animate: animate)
            }
        }
        let window = FixedWidthWindow(contentRect: NSRect(x: 0, y: 0, width: 761, height: 600),
                                      styleMask: [.titled, .resizable], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        defer { window.close() }
        let controller = WorkspaceViewController(layout: WorkspaceLayout(editorWidth: 480),
                                                  animationDuration: 0) { _ in
            NSRect(x: 0, y: 0, width: 1_800, height: 1_200)
        }
        window.contentViewController = controller
        #expect(!controller.toggle(.inspector))
        #expect(!controller.layout.inspectorVisible)
        #expect(window.contentMinSize.width == 761)
        #expect(controller.editorView.frame.width == 480)
        #expect(controller.canToggle(.navigator))
    }

    @Test func userChangesToWindowDuringAnimationSurviveSubsequentFrames() {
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
        display.width = 900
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
            if !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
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
            }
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

    @Test func movingWindowUpdatesRoomForExpansionWithoutShiftingLeftEdge() {
        let fixture = WorkspaceFixture(editorWidth: 480, screenWidth: 1_200)
        defer { fixture.window.close() }
        let window = fixture.window
        let controller = fixture.controller
        window.setFrameOrigin(NSPoint(x: 400, y: 100))
        #expect(!controller.canToggle(.inspector))
        #expect(!controller.toggle(.inspector))
        #expect(window.frame.minX == 400)

        #expect(controller.toggle(.navigator))
        #expect(window.frame.minX == 400)
        window.setFrameOrigin(NSPoint(x: 440, y: 100))
        #expect(!controller.canToggle(.navigator))
        #expect(!controller.toggle(.navigator))
        #expect(window.frame.minX == 440)
        window.setFrameOrigin(NSPoint(x: 439, y: 100))
        #expect(controller.canToggle(.navigator))
        #expect(controller.toggle(.navigator))
        #expect(window.frame.minX == 439)
        #expect(window.frame.maxX == 1_200)
        #expect(controller.editorView.frame.minX == 281)
    }

    @Test func insufficientScreenSpaceLeavesWindowAndEditorUnchanged() {
        let fixture = WorkspaceFixture(editorWidth: 480, screenWidth: 900)
        defer { fixture.window.close() }
        let original = fixture.controller.layout
        let frame = fixture.window.frame
        fixture.probe.widthChanges.removeAll()

        #expect(!fixture.controller.canToggle(.inspector))
        #expect(!fixture.controller.toggle(.inspector))
        #expect(fixture.controller.layout == original)
        #expect(fixture.window.frame == frame)
        #expect(fixture.probe.widthChanges.isEmpty)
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
private final class WorkspaceFixture {
    let probe = WidthRecordingView()
    let controller: WorkspaceViewController
    let window: NSWindow

    var contentWidth: CGFloat { window.contentRect(forFrameRect: window.frame).width }

    init(editorWidth: CGFloat, screenWidth: CGFloat = 3_000, animationDuration: TimeInterval = 0,
         navigatorVisible: Bool = true) {
        let editor = NSViewController()
        editor.view = probe
        let layout = WorkspaceLayout(editorWidth: editorWidth, navigatorVisible: navigatorVisible)
        controller = WorkspaceViewController(layout: layout, editor: editor, animationDuration: animationDuration) { _ in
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
