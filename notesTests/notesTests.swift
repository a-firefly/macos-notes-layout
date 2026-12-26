import Foundation
import Testing
@testable import notes

@MainActor
struct WorkspaceLayoutTests {
    @Test func openingInspectorUsesOnlyMarginsBeyondFortyPoints() {
        let original = WorkspaceLayout()
        let opened = original.toggling(.inspector)
        #expect(opened.editorWidth == 880)
        #expect(opened.contentWidth == 1_422)
        #expect(opened.toggling(.inspector) == original)

        for width: CGFloat in [480, 720, 880] {
            let narrow = WorkspaceLayout(editorWidth: width)
            #expect(narrow.toggling(.inspector).editorWidth == width)
            #expect(narrow.toggling(.inspector).contentWidth == narrow.contentWidth + 261)
        }
    }

    @Test func bothPanesCanShareExtraMarginsAndCloseInEitherOrder() {
        let original = WorkspaceLayout(editorWidth: 1_200, navigatorVisible: false)
        for (first, second) in [(WorkspacePane.navigator, WorkspacePane.inspector), (.inspector, .navigator)] {
            let one = original.toggling(first)
            #expect(one.contentWidth == 1_200)
            let both = one.toggling(second)
            #expect(both.editorWidth == 880)
            #expect(both.contentWidth == 1_422)
            #expect(both.toggling(second) == one)
            #expect(both.toggling(first).toggling(second) == original)
        }
    }

    @Test func explicitResizesReplacePreviouslyConsumedMargins() {
        var opened = WorkspaceLayout().toggling(.inspector)
        opened.resizeContent(to: 1_142)
        #expect(opened.toggling(.inspector).editorWidth == 600)

        opened = WorkspaceLayout().toggling(.inspector)
        opened.resizePane(.inspector, translation: -50)
        #expect(opened.toggling(.inspector).editorWidth == 830)
    }

    @Test func inspectorDragChangesEditorInOppositeDirectionAndStopsAtBothLimits() {
        var layout = WorkspaceLayout(editorWidth: 600, inspectorVisible: true)
        layout.resizePane(.inspector, translation: -50)
        #expect(layout.inspectorWidth == 310)
        #expect(layout.editorWidth == 550)
        layout.resizePane(.inspector, translation: -1_000)
        #expect(layout.inspectorWidth == 360)
        #expect(layout.editorWidth == 500)
        layout.resizePane(.inspector, translation: 1_000)
        #expect(layout.inspectorWidth == 220)
        #expect(layout.editorWidth == 640)
        #expect(layout.contentWidth == 1_142)
    }
}
