import Foundation

enum WorkspacePane {
    case navigator
    case inspector
}

/// The editor width is independent of pane visibility. Only an explicit window
/// resize or divider drag changes it.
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

    var sidebarsWidth: CGFloat {
        (navigatorVisible ? navigatorWidth + Self.dividerWidth : 0)
            + (inspectorVisible ? inspectorWidth + Self.dividerWidth : 0)
    }

    var contentWidth: CGFloat { editorWidth + sidebarsWidth }
    var minimumContentWidth: CGFloat { Self.minimumEditorWidth + sidebarsWidth }
    var editorOriginX: CGFloat { navigatorVisible ? navigatorWidth + Self.dividerWidth : 0 }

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
        return result
    }

    mutating func resizeContent(to width: CGFloat) {
        editorWidth = max(Self.minimumEditorWidth, width - sidebarsWidth)
    }

    mutating func resizePane(_ pane: WorkspacePane, translation: CGFloat) {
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
    }
}
