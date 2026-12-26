import Foundation

enum WorkspacePane {
    case navigator
    case inspector
}

/// Toggling panes can use the editor's extra margins without reflowing the note.
struct WorkspaceLayout: Equatable {
    static let horizontalPadding: CGFloat = 40
    static let minimumEditorWidth = NoteView.minimumWidth + 2 * horizontalPadding
    static let dividerWidth: CGFloat = 1
    static let navigatorWidths: ClosedRange<CGFloat> = 200...400
    static let inspectorWidths: ClosedRange<CGFloat> = 220...360

    var editorWidth: CGFloat = 919
    var navigatorWidth: CGFloat = 280
    var inspectorWidth: CGFloat = 260
    var navigatorVisible = true
    var inspectorVisible = false

    // Each pane returns only the space it used, even if the other pane closes first.
    private(set) var consumedMargins: [WorkspacePane: CGFloat] = [:]

    var navigatorExtent: CGFloat { navigatorVisible ? navigatorWidth + Self.dividerWidth : 0 }
    var inspectorExtent: CGFloat { inspectorVisible ? inspectorWidth + Self.dividerWidth : 0 }
    var sidebarsWidth: CGFloat { navigatorExtent + inspectorExtent }
    var contentWidth: CGFloat { editorWidth + sidebarsWidth }
    var minimumContentWidth: CGFloat { Self.minimumEditorWidth + sidebarsWidth }

    func isVisible(_ pane: WorkspacePane) -> Bool {
        switch pane {
        case .navigator: navigatorVisible
        case .inspector: inspectorVisible
        }
    }

    func toggling(_ pane: WorkspacePane) -> Self {
        var result = self
        switch pane {
        case .navigator: result.navigatorVisible.toggle()
        case .inspector: result.inspectorVisible.toggle()
        }
        if result.isVisible(pane) {
            let spare = editorWidth - NoteView.maximumWidth - 2 * Self.horizontalPadding
            let used = min(max(0, spare), result.sidebarsWidth - sidebarsWidth)
            if used > 0 {
                result.consumedMargins[pane] = used
                result.editorWidth -= used
            }
        } else {
            result.editorWidth += result.consumedMargins.removeValue(forKey: pane) ?? 0
        }
        return result
    }

    mutating func resizeContent(to width: CGFloat) {
        let resized = max(Self.minimumEditorWidth, width - sidebarsWidth)
        guard resized != editorWidth else { return }
        editorWidth = resized
        consumedMargins.removeAll()
    }

    mutating func resizePane(_ pane: WorkspacePane, translation: CGFloat) {
        let previousWidth = editorWidth
        switch pane {
        case .navigator:
            let available = navigatorWidth + editorWidth
            let maximum = min(Self.navigatorWidths.upperBound, available - Self.minimumEditorWidth)
            navigatorWidth = min(maximum, max(Self.navigatorWidths.lowerBound, navigatorWidth + translation))
            editorWidth = available - navigatorWidth
        case .inspector:
            let available = inspectorWidth + editorWidth
            let maximum = min(Self.inspectorWidths.upperBound, available - Self.minimumEditorWidth)
            inspectorWidth = min(maximum, max(Self.inspectorWidths.lowerBound, inspectorWidth - translation))
            editorWidth = available - inspectorWidth
        }
        if editorWidth != previousWidth { consumedMargins.removeAll() }
    }
}
