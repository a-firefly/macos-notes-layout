import Foundation
import Testing
@testable import notes

@MainActor
struct WorkspaceLayoutTests {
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
