import AppKit

final class WorkspaceContainer: NSView {
    var onResize: ((NSSize, Bool) -> Void)?
    var onWindowDetach: (() -> Void)?
    var onWindowChange: ((NSWindow?) -> Void)?
    override var isFlipped: Bool { true }

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        autoresizesSubviews = false
        wantsLayer = true
        layer?.backgroundColor = NSColor.white.cgColor
        layer?.masksToBounds = true
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func setFrameSize(_ newSize: NSSize) {
        let previousWidth = bounds.width
        super.setFrameSize(newSize)
        onResize?(bounds.size, bounds.width != previousWidth)
    }

    override func viewWillMove(toWindow newWindow: NSWindow?) {
        // Restoring .resizable after the content view is gone can zero the old window's frame.
        if let window, window !== newWindow { onWindowDetach?() }
        super.viewWillMove(toWindow: newWindow)
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        onWindowChange?(window)
    }
}

final class WorkspacePanel: NSView {
    static let background = NSColor(srgbRed: 0.925, green: 0.922, blue: 0.922, alpha: 1)

    init(label: String, identifier: String) {
        super.init(frame: .zero)
        wantsLayer = true
        layer?.backgroundColor = Self.background.cgColor
        setAccessibilityElement(true)
        setAccessibilityRole(.group)
        setAccessibilityLabel(label)
        setAccessibilityIdentifier(identifier)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
}

final class WorkspaceDivider: NSView {
    var onDrag: ((NSPanGestureRecognizer) -> Void)?

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        addGestureRecognizer(NSPanGestureRecognizer(target: self, action: #selector(dragged)))
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func resetCursorRects() {
        addCursorRect(bounds, cursor: .resizeLeftRight)
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func draw(_ dirtyRect: NSRect) {
        NSColor.separatorColor.setFill()
        let width = WorkspaceLayout.dividerWidth
        NSRect(x: bounds.midX - width / 2, y: 0, width: width, height: bounds.height).fill()
    }

    @objc private func dragged(_ recognizer: NSPanGestureRecognizer) { onDrag?(recognizer) }
}
