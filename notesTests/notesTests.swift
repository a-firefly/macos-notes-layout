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

    @Test func initialNavigatorAndMixedCyclesReturnToTheSameGeometry() {
        let initial = WorkspaceLayout()
        let closed = initial.toggling(.navigator)
        #expect(closed.contentWidth == 1200)
        #expect(closed.editorWidth == 1200)
        #expect(closed.toggling(.navigator) == initial)
        let both = initial.toggling(.inspector)
        #expect(both.toggling(.navigator) == closed.toggling(.inspector))
        #expect(both.toggling(.navigator).toggling(.inspector) == closed)
    }

    @Test func resizingKeepsMarginsAndDividerEditsKeepWindowWhenNoteFits() {
        let initial = WorkspaceLayout(editorWidth: 1200, navigatorVisible: false)
        var opened = initial.toggling(.navigator)
        opened.resizeContent(to: 1300)
        #expect(opened.toggling(.navigator).contentWidth == 1300)
        opened.resizeContent(to: 1201)
        #expect(opened.toggling(.navigator).contentWidth == 1201)
        opened = initial.toggling(.navigator)
        opened.resizePane(.navigator, translation: 30)
        let closed = opened.toggling(.navigator)
        #expect(closed.contentWidth == 1200)
        #expect(closed.navigatorWidth == 310)
        #expect(closed.toggling(.navigator) == opened)
    }

    @Test func partiallyConsumedMarginsSurviveAnExplicitWindowResize() {
        var opened = WorkspaceLayout(editorWidth: 1000, navigatorVisible: false).toggling(.inspector)
        #expect(opened.contentWidth == 1141)
        opened.resizeContent(to: 1142)
        opened.resizeContent(to: 1241)
        #expect(opened.editorWidth == 980)
        #expect(opened.toggling(.inspector).contentWidth == 1100)
        #expect(opened.toggling(.navigator).toggling(.navigator) == opened)
    }

    @Test func scrollGutterChangesMinimumAndExpansionThresholds() {
        for gutter: CGFloat in [0, 13, 17] {
            let layout = WorkspaceLayout(editorWidth: 1000, navigatorVisible: false, scrollerWidth: gutter)
            #expect(layout.minimumContentWidth == 480 + gutter)
            let inspector = layout.toggling(.inspector)
            #expect(inspector.editorWidth == 880 + gutter)
            #expect(inspector.contentWidth == 1141 + gutter)
            #expect(inspector.noteWidth == 800)
            #expect(inspector.toggling(.inspector) == layout)
        }
    }

    @Test func allPaneSequencesPreserveNoteAndReturnToBaseline() {
        for width: CGFloat in [480, 879, 880, 881, 1000, 1140, 1141, 1161, 1200, 1421, 1422, 1500] {
            let initial = WorkspaceLayout(editorWidth: width, navigatorVisible: false)
            for mask in 0..<64 {
                var layout = initial
                for bit in 0..<6 {
                    let pane: WorkspacePane = mask & (1 << bit) == 0 ? .navigator : .inspector
                    let next = layout.toggling(pane)
                    let expected = max(width, min(width, 880) + next.sidebarsWidth)
                    #expect(next.contentWidth == expected)
                    #expect(min(next.editorWidth - 80, 800) == min(width - 80, 800))
                    #expect(next.toggling(pane) == layout)
                    layout = next
                }
                if layout.navigatorVisible { layout = layout.toggling(.navigator) }
                if layout.inspectorVisible { layout = layout.toggling(.inspector) }
                #expect(layout == initial)
            }
        }
    }

    @Test func fullScreenKeepsNarrowNoteWidthOnCollapse() {
        var layout = WorkspaceLayout(editorWidth: 600)
        layout.enterFullScreen(width: 881)
        let closed = layout.toggling(.navigator)
        #expect(closed.contentWidth == 881)
        #expect(closed.noteWidth == 520)
        #expect(closed.toggling(.navigator) == layout)
    }

    @Test func narrowerThanFullNoteCannotRestoreMarginsWithoutReflow() {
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
