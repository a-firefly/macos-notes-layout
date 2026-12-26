import AppKit
import Testing
@testable import notes

@MainActor
@Suite(.serialized)
struct WorkspaceViewControllerTests {
    @Test func animatedPaneTransitionsKeepEditorWidthAtEveryFrame() {
        let fixture = WorkspaceFixture(editorWidth: 480, animationDuration: 60)
        defer { fixture.window.close() }
        fixture.window.setFrameOrigin(NSPoint(x: 500, y: 100))
        let editor = fixture.controller.editorView
        fixture.probe.widthChanges.removeAll()

        for pane in [WorkspacePane.navigator, .inspector, .navigator, .inspector] {
            let originalWidth = fixture.contentWidth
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
                    if pane == .navigator {
                        #expect(abs(fixture.window.frame.minX + editor.frame.minX - originalEditorX) < 1)
                    }
                }
                fixture.controller.advanceTransition(to: 1)
            }
            #expect(!fixture.controller.isTransitioning)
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

    @Test func navigatorTogglePreservesEditorScreenPositionWhenThereIsRoom() {
        let fixture = WorkspaceFixture(editorWidth: 480)
        defer { fixture.window.close() }
        fixture.window.setFrameOrigin(NSPoint(x: 500, y: 100))
        let originalX = fixture.window.frame.minX + fixture.controller.editorView.frame.minX

        #expect(fixture.controller.toggle(.navigator))
        #expect(fixture.window.frame.minX + fixture.controller.editorView.frame.minX == originalX)
        #expect(fixture.controller.toggle(.navigator))
        #expect(fixture.window.frame.minX + fixture.controller.editorView.frame.minX == originalX)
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

    init(editorWidth: CGFloat, screenWidth: CGFloat = 3_000, animationDuration: TimeInterval = 0) {
        let editor = NSViewController()
        editor.view = probe
        let layout = WorkspaceLayout(editorWidth: editorWidth)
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
