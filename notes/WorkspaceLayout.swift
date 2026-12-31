import Foundation

enum WorkspacePane {
    case navigator
    case inspector
}

struct WorkspaceLayout: Equatable {
    static let noteWidths: ClosedRange<CGFloat> = 400...800
    static let horizontalPadding: CGFloat = 40
    static let dividerWidth: CGFloat = 1
    static let navigatorWidths: ClosedRange<CGFloat> = 200...400
    static let inspectorWidths: ClosedRange<CGFloat> = 220...360

    private(set) var navigatorWidth: CGFloat
    private(set) var inspectorWidth: CGFloat
    private(set) var navigatorVisible: Bool
    private(set) var inspectorVisible: Bool
    private(set) var scrollerWidth: CGFloat
    // All visibility combinations share one baseline. Pane toggles never rewrite it.
    private var widthWithoutPanes: CGFloat = 0
    private(set) var fullScreenNoteWidth: CGFloat?

    // Preserve the manually sized reader under the panes present at resize.
    // A newly opened pane can still use spare margins first.
    private struct ManualExpansion: Equatable {
        let editorWidth: CGFloat
        var navigator: Bool
        var inspector: Bool
    }
    private var manualExpansion: ManualExpansion?

    init(editorWidth: CGFloat = 919, navigatorWidth: CGFloat = 280, inspectorWidth: CGFloat = 260,
         navigatorVisible: Bool = true, inspectorVisible: Bool = false, scrollerWidth: CGFloat = 0) {
        self.navigatorWidth = navigatorWidth
        self.inspectorWidth = inspectorWidth
        self.navigatorVisible = navigatorVisible
        self.inspectorVisible = inspectorVisible
        self.scrollerWidth = scrollerWidth
        setBaseline(contentWidth: editorWidth + sidebarsWidth)
    }

    var navigatorExtent: CGFloat { navigatorVisible ? navigatorWidth + Self.dividerWidth : 0 }
    var inspectorExtent: CGFloat { inspectorVisible ? inspectorWidth + Self.dividerWidth : 0 }
    var sidebarsWidth: CGFloat { navigatorExtent + inspectorExtent }
    private var overhead: CGFloat { 2 * Self.horizontalPadding + scrollerWidth }
    private var minimumEditorWidth: CGFloat { Self.noteWidths.lowerBound + overhead }
    var minimumContentWidth: CGFloat { minimumEditorWidth + sidebarsWidth }
    var noteWidth: CGFloat { fullScreenNoteWidth ?? min(Self.noteWidths.upperBound, widthWithoutPanes - overhead) }
    var contentWidth: CGFloat {
        if fullScreenNoteWidth != nil { return widthWithoutPanes }
        let required = max(widthWithoutPanes, noteWidth + overhead + sidebarsWidth)
        guard let expansion = manualExpansion else { return required }
        let retained = expansion.editorWidth
            + (expansion.navigator ? navigatorExtent : 0)
            + (expansion.inspector ? inspectorExtent : 0)
        return max(required, retained)
    }
    var editorWidth: CGFloat { contentWidth - sidebarsWidth }
    var fitsFullScreen: Bool { editorWidth >= noteWidth + overhead }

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
        // Release only the closed pane's share. Reopening it must consume
        // any spare margins before asking the window to grow again.
        if var expansion = manualExpansion {
            expansion.navigator = expansion.navigator && result.navigatorVisible
            expansion.inspector = expansion.inspector && result.inspectorVisible
            result.manualExpansion = expansion.navigator || expansion.inspector ? expansion : nil
        }
        return result
    }

    // With a narrow note, closing a pane must shrink the window to avoid reflow.
    // At maximum note width the freed space can instead become margins.
    private mutating func setBaseline(contentWidth width: CGFloat) {
        manualExpansion = nil
        if let previousNote = fullScreenNoteWidth {
            // A display or scrollbar change can invalidate the current combination.
            // Never ask a full-screen window to expand or overwrite saved pane widths.
            widthWithoutPanes = width
            let needsSpace = width < minimumContentWidth
            if needsSpace { inspectorVisible = false }
            if width < minimumContentWidth { navigatorVisible = false }
            let limit = needsSpace ? previousNote : Self.noteWidths.upperBound
            fullScreenNoteWidth = max(Self.noteWidths.lowerBound, min(limit, width - sidebarsWidth - overhead))
        } else {
            let editor = max(minimumEditorWidth, width - sidebarsWidth)
            widthWithoutPanes = editor >= Self.noteWidths.upperBound + overhead ? editor + sidebarsWidth : editor
        }
    }

    mutating func enterFullScreen(width: CGFloat) {
        fullScreenNoteWidth = noteWidth
        setBaseline(contentWidth: width)
    }

    mutating func resizeContent(to width: CGFloat) {
        let previous = contentWidth
        guard width != previous else { return }
        let fullNote = Self.noteWidths.upperBound + overhead
        if fullScreenNoteWidth == nil, widthWithoutPanes >= fullNote, previous > widthWithoutPanes,
           width - sidebarsWidth >= fullNote {
            // Keep the part originally paid for by margins, even for a 1pt resize.
            widthWithoutPanes += width - previous
            manualExpansion = ManualExpansion(editorWidth: width - sidebarsWidth,
                                              navigator: navigatorVisible, inspector: inspectorVisible)
        } else {
            setBaseline(contentWidth: width)
        }
    }

    mutating func updateScrollerWidth(_ width: CGFloat) {
        guard scrollerWidth != width else { return }
        let current = contentWidth
        scrollerWidth = width
        setBaseline(contentWidth: current)
    }

    mutating func resizePane(_ pane: WorkspacePane, translation: CGFloat) {
        let width = contentWidth
        let previous = sidebarsWidth
        switch pane {
        case .navigator:
            let maximum = min(Self.navigatorWidths.upperBound, navigatorWidth + editorWidth - minimumEditorWidth)
            navigatorWidth = min(maximum, max(Self.navigatorWidths.lowerBound, navigatorWidth + translation))
        case .inspector:
            let maximum = min(Self.inspectorWidths.upperBound, inspectorWidth + editorWidth - minimumEditorWidth)
            inspectorWidth = min(maximum, max(Self.inspectorWidths.lowerBound, inspectorWidth - translation))
        }
        if previous != sidebarsWidth { setBaseline(contentWidth: width) }
    }
}
