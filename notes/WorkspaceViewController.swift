import AppKit
import Observation
import SwiftUI

@MainActor
@Observable
final class WorkspaceViewController: NSViewController {
    private(set) var layout: WorkspaceLayout
    private var visibleScreen: NSRect?
    private var fullScreen = false

    @ObservationIgnored private weak var window: NSWindow?
    @ObservationIgnored private let editorController: NSViewController
    @ObservationIgnored private let screenFrame: (NSWindow) -> NSRect?
    @ObservationIgnored private let navigator = WorkspacePanel(label: "笔记导航器", identifier: "navigator")
    @ObservationIgnored private let inspector = WorkspacePanel(label: "检查器", identifier: "inspector")
    @ObservationIgnored private let navigatorDivider = WorkspaceDivider()
    @ObservationIgnored private let inspectorDivider = WorkspaceDivider()
    @ObservationIgnored private var changingPanes = false
    @ObservationIgnored private var pendingContentWidth: CGFloat?
    @ObservationIgnored private var dividerStart: WorkspaceLayout?
    @ObservationIgnored private var contentLayoutObservation: NSKeyValueObservation?

    var editorView: NSView { editorController.view }

    init(layout: WorkspaceLayout = WorkspaceLayout(), editor: NSViewController? = nil,
         screenFrame: @escaping (NSWindow) -> NSRect? = { $0.screen?.visibleFrame }) {
        self.layout = layout
        self.screenFrame = screenFrame
        editorController = editor ?? NSHostingController(rootView: NoteBodyView())
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func loadView() {
        let container = WorkspaceContainer(frame: NSRect(x: 0, y: 0, width: layout.contentWidth, height: 600))
        container.onResize = { [weak self] in self?.containerResized(to: $0) }
        container.onWindowChange = { [weak self] in self?.attach(to: $0) }
        view = container

        addChild(editorController)
        for child in [navigator, editorView, inspector, navigatorDivider, inspectorDivider] {
            child.autoresizingMask = []
            container.addSubview(child)
        }
        navigatorDivider.onDrag = { [weak self] in self?.dragDivider(.navigator, recognizer: $0) }
        inspectorDivider.onDrag = { [weak self] in self?.dragDivider(.inspector, recognizer: $0) }
        applyPaneFrames()
    }

    func canToggle(_ pane: WorkspacePane) -> Bool {
        guard !fullScreen else { return false }
        let target = layout.toggling(pane)
        return visibleScreen.map { target.contentWidth <= $0.width } ?? true
    }

    func toggleHelp(_ pane: WorkspacePane) -> String {
        if fullScreen { return "全屏模式下无法调整窗口宽度" }
        if !canToggle(pane) { return "屏幕空间不足，无法在保持正文宽度时展开侧栏" }
        switch pane {
        case .navigator: return layout.navigatorVisible ? "隐藏导航器" : "显示导航器"
        case .inspector: return layout.inspectorVisible ? "隐藏检查器" : "显示检查器"
        }
    }

    @discardableResult
    func toggle(_ pane: WorkspacePane) -> Bool {
        guard canToggle(pane) else { return false }
        loadViewIfNeeded()
        let original = layout
        let target = original.toggling(pane)
        let originalFrame = window?.frame
        let targetFrame = window.map { windowFrame(for: target, pane: pane, window: $0) }

        // The native editor view has an explicit frame throughout this transaction.
        // Window callbacks and delayed SwiftUI sizing proposals cannot rebalance it.
        changingPanes = true
        pendingContentWidth = window == nil ? nil : target.contentWidth
        window?.disableScreenUpdatesUntilFlush()
        layout = target
        updateMinimumWindowSize()
        if let targetFrame, let window {
            window.setFrame(targetFrame, display: false, animate: false)
            let actualWidth = window.contentRect(forFrameRect: window.frame).width
            if abs(actualWidth - target.contentWidth) > 0.5 {
                layout = original
                pendingContentWidth = nil
                updateMinimumWindowSize()
                if let originalFrame { window.setFrame(originalFrame, display: false, animate: false) }
                applyPaneFrames()
                changingPanes = false
                return false
            }
        }
        applyPaneFrames()
        changingPanes = false
        if abs(view.bounds.width - target.contentWidth) <= 0.5 { pendingContentWidth = nil }
        return true
    }

    private func attach(to newWindow: NSWindow?) {
        guard newWindow !== window else { return }
        if let window { NotificationCenter.default.removeObserver(self, name: nil, object: window) }
        contentLayoutObservation = nil
        window = newWindow
        if let newWindow {
            // The same pane surfaces continue behind the native toolbar, so
            // their colors and column boundaries stay continuous.
            newWindow.styleMask.insert(.fullSizeContentView)
            newWindow.titlebarAppearsTransparent = true
            newWindow.titlebarSeparatorStyle = .none
            contentLayoutObservation = newWindow.observe(\.contentLayoutRect, options: [.new]) { [weak self] _, _ in
                MainActor.assumeIsolated { self?.applyPaneFrames() }
            }
            for name in [NSWindow.didChangeScreenNotification, NSWindow.didEnterFullScreenNotification,
                         NSWindow.didExitFullScreenNotification] {
                NotificationCenter.default.addObserver(self, selector: #selector(windowEnvironmentChanged),
                                                       name: name, object: newWindow)
            }
        }
        windowEnvironmentChanged()
        containerResized(to: view.bounds.size)
        updateMinimumWindowSize()
    }

    @objc private func windowEnvironmentChanged() {
        visibleScreen = window.flatMap(screenFrame)
        fullScreen = window?.styleMask.contains(.fullScreen) ?? false
    }

    private func containerResized(to size: NSSize) {
        guard size.width > 0 else { return }
        if !changingPanes {
            if let expected = pendingContentWidth {
                if abs(size.width - expected) <= 0.5 { pendingContentWidth = nil }
            } else {
                layout.resizeContent(to: size.width)
            }
        }
        applyPaneFrames()
    }

    private func applyPaneFrames() {
        guard isViewLoaded else { return }
        let height = view.bounds.height
        var x: CGFloat = 0
        navigator.isHidden = !layout.navigatorVisible
        navigatorDivider.isHidden = !layout.navigatorVisible
        if layout.navigatorVisible {
            navigator.frame = NSRect(x: x, y: 0, width: layout.navigatorWidth, height: height)
            x += layout.navigatorWidth
            navigatorDivider.frame = NSRect(x: x - 3, y: 0, width: 7, height: height)
            x += WorkspaceLayout.dividerWidth
        }
        // Only the pane backgrounds extend under the toolbar. Keep the reading
        // viewport inside the unobscured native content area.
        let contentArea = window.map { view.convert($0.contentLayoutRect, from: nil).intersection(view.bounds) }
            ?? view.bounds
        let editorFrame = NSRect(x: x, y: contentArea.minY, width: layout.editorWidth, height: contentArea.height)
        if editorView.frame != editorFrame { editorView.frame = editorFrame }
        x += layout.editorWidth
        inspector.isHidden = !layout.inspectorVisible
        inspectorDivider.isHidden = !layout.inspectorVisible
        if layout.inspectorVisible {
            inspectorDivider.frame = NSRect(x: x - 3, y: 0, width: 7, height: height)
            x += WorkspaceLayout.dividerWidth
            inspector.frame = NSRect(x: x, y: 0, width: layout.inspectorWidth, height: height)
        }
    }

    private func updateMinimumWindowSize() {
        guard let window else { return }
        var minimum = window.contentMinSize
        minimum.width = layout.minimumContentWidth
        if window.contentMinSize != minimum { window.contentMinSize = minimum }
    }

    private func windowFrame(for target: WorkspaceLayout, pane: WorkspacePane, window: NSWindow) -> NSRect {
        var frame = window.frame
        let oldWidth = frame.width
        let content = NSRect(x: 0, y: 0, width: target.contentWidth, height: 0)
        frame.size.width = window.frameRect(forContentRect: content).width
        if pane == .navigator { frame.origin.x -= frame.width - oldWidth }
        if let screen = visibleScreen {
            frame.origin.x = min(max(frame.minX, screen.minX), screen.maxX - frame.width)
        }
        return frame
    }

    private func dragDivider(_ pane: WorkspacePane, recognizer: NSPanGestureRecognizer) {
        switch recognizer.state {
        case .began, .changed, .ended:
            if recognizer.state == .began { dividerStart = layout }
            guard var target = dividerStart else { return }
            target.resizePane(pane, translation: recognizer.translation(in: view).x)
            layout = target
            applyPaneFrames()
            updateMinimumWindowSize()
            if recognizer.state == .ended { dividerStart = nil }
        case .cancelled: dividerStart = nil
        default: break
        }
    }
}

private final class WorkspaceContainer: NSView {
    var onResize: ((NSSize) -> Void)?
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
        super.setFrameSize(newSize)
        onResize?(newSize)
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        onWindowChange?(window)
    }
}

private final class WorkspacePanel: NSView {
    init(label: String, identifier: String) {
        super.init(frame: .zero)
        wantsLayer = true
        layer?.backgroundColor = NSColor(srgbRed: 0.925, green: 0.922, blue: 0.922, alpha: 1).cgColor
        setAccessibilityElement(true)
        setAccessibilityRole(.group)
        setAccessibilityLabel(label)
        setAccessibilityIdentifier(identifier)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
}

private final class WorkspaceDivider: NSView {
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
        NSRect(x: bounds.midX - 0.5, y: 0, width: 1, height: bounds.height).fill()
    }

    @objc private func dragged(_ recognizer: NSPanGestureRecognizer) { onDrag?(recognizer) }
}
