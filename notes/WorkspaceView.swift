import SwiftUI

struct WorkspaceView: NSViewControllerRepresentable {
    let controller: WorkspaceViewController

    func makeNSViewController(context: Context) -> WorkspaceViewController {
        controller
    }

    func updateNSViewController(_ controller: WorkspaceViewController, context: Context) {
        // Keep the editor's hosting controller and root view alive across toolbar updates.
    }
}

@Observable
final class NoteViewport {
    var maximumWidth = WorkspaceLayout.noteWidths.upperBound
    @ObservationIgnored var onScrollerWidthChange: ((CGFloat) -> Void)?
}

struct NoteBodyView: View {
    let viewport: NoteViewport

    var body: some View {
        ScrollView {
            NoteView(maximumWidth: viewport.maximumWidth)
                .padding(.horizontal, WorkspaceLayout.horizontalPadding)
                .padding(.vertical, 8)
                .frame(minWidth: 0, maxWidth: .infinity)
                .background(ScrollViewportReader(viewport: viewport))
        }
        .background(.white)
        .accessibilityLabel("笔记正文")
        .accessibilityIdentifier("noteBody")
        .preferredColorScheme(.light)
    }
}

// A change to the system scrollbar style can resize the native clip view
// without resizing the SwiftUI document or its hosting controller.
private struct ScrollViewportReader: NSViewRepresentable {
    let viewport: NoteViewport

    func makeNSView(context: Context) -> Reader {
        let reader = Reader()
        reader.viewport = viewport
        return reader
    }

    func updateNSView(_ reader: Reader, context: Context) {}

    final class Reader: NSView {
        weak var viewport: NoteViewport?
        private var pending = false
        private var lastWidth: CGFloat?

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            let center = NotificationCenter.default
            center.removeObserver(self)
            guard window != nil, let clip = enclosingScrollView?.contentView else { return }
            clip.postsFrameChangedNotifications = true
            center.addObserver(self, selector: #selector(measureAfterLayout),
                               name: NSView.frameDidChangeNotification, object: clip)
            measureAfterLayout()
        }

        @objc private func measureAfterLayout() {
            guard !pending else { return }
            pending = true
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                pending = false
                guard window != nil, let scroll = enclosingScrollView, scroll.contentSize.width > 0 else { return }
                let width = max(0, scroll.bounds.width - scroll.contentSize.width)
                guard width != lastWidth else { return }
                lastWidth = width
                viewport?.onScrollerWidthChange?(width)
            }
        }

        override func hitTest(_ point: NSPoint) -> NSView? { nil }
    }
}
