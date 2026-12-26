import AppKit
import Observation
import SwiftUI

@MainActor
@Observable
final class WorkspaceViewController: NSViewController {
    private(set) var layout: WorkspaceLayout
    private let coordinator: WorkspaceWindowCoordinator
    private var window: NSWindow? { coordinator.window }
    private var transition: WorkspacePaneAnimator?

    var navigatorExtent: CGFloat {
        guard let transition else { return layout.navigatorExtent }
        return transition.interpolate(transition.original.navigatorExtent, layout.navigatorExtent)
    }

    private var inspectorExtent: CGFloat {
        guard let transition else { return layout.inspectorExtent }
        return transition.interpolate(transition.original.inspectorExtent, layout.inspectorExtent)
    }

    @ObservationIgnored private let editorController: NSViewController
    @ObservationIgnored private let navigator = WorkspacePanel(label: "笔记导航器", identifier: "navigator")
    @ObservationIgnored private let inspector = WorkspacePanel(label: "检查器", identifier: "inspector")
    @ObservationIgnored private let navigatorDivider = WorkspaceDivider()
    @ObservationIgnored private let inspectorDivider = WorkspaceDivider()
    @ObservationIgnored private var dividerStart: WorkspaceLayout?
    @ObservationIgnored private let animationDuration: TimeInterval

    var editorView: NSView { editorController.view }
    var displayedContentWidth: CGFloat { navigatorExtent + layout.editorWidth + inspectorExtent }
    var isTransitioning: Bool { transition != nil }
    var minimumContentWidth: CGFloat {
        guard let transition else { return layout.minimumContentWidth }
        return min(transition.original.minimumContentWidth, layout.minimumContentWidth)
    }

    init(layout: WorkspaceLayout? = nil, editor: NSViewController? = nil,
         animationDuration: TimeInterval = 0.22,
         screenFrame: @escaping @MainActor (NSWindow) -> NSRect? = { $0.screen?.visibleFrame }) {
        let layout = layout ?? WorkspaceLayout()
        self.layout = layout
        self.animationDuration = animationDuration
        coordinator = WorkspaceWindowCoordinator(screenFrame: screenFrame)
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
        guard !coordinator.fullScreen, !isTransitioning else { return false }
        if layout.isVisible(pane) { return true }
        guard let available = coordinator.availableFrameWidth else { return true }
        return coordinator.frameWidth(for: layout.toggling(pane)) <= available
    }

    func toggleHelp(_ pane: WorkspacePane) -> String {
        if isTransitioning { return "正在切换侧栏" }
        if coordinator.fullScreen { return "全屏模式下无法调整窗口宽度" }
        if !canToggle(pane) { return "窗口右侧空间不足，请将窗口向左移动或缩小窗口后再展开侧栏" }
        switch pane {
        case .navigator: return layout.navigatorVisible ? "隐藏导航器" : "显示导航器"
        case .inspector: return layout.inspectorVisible ? "隐藏检查器" : "显示检查器"
        }
    }

    /// Returns the final result for synchronous changes, or whether animation started.
    @discardableResult
    func toggle(_ pane: WorkspacePane) -> Bool {
        coordinator.refresh()
        guard canToggle(pane) else { return false }
        loadViewIfNeeded()
        let target = layout.toggling(pane)
        guard let window else {
            layout = target
            applyPaneFrames()
            return true
        }

        let animator = WorkspacePaneAnimator(original: layout, startWidth: window.frame.width,
                                             endWidth: coordinator.frameWidth(for: target))
        transition = animator
        layout = target
        coordinator.setMinimumWidth(minimumContentWidth)
        if animationDuration > 0, !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
            animator.start(duration: animationDuration) { [weak self] in self?.advanceTransition(to: $0) }
            return true
        }
        advanceTransition(to: 1)
        return layout.isVisible(pane) == target.isVisible(pane)
    }

    /// Tests drive the same frames as the timer.
    func advanceTransition(to progress: Double) {
        guard let animator = transition else { return }
        let result = window.map {
            animator.advance(to: progress, window: $0, targetWidth: layout.contentWidth)
        } ?? .rejected
        switch result {
        case .running, .completed: break
        case .rejected: layout = animator.original
        case .resized:
            // A manual resize takes precedence. Only keep an opening pane if it fits.
            if view.bounds.width < layout.minimumContentWidth { layout = animator.original }
            layout.resizeContent(to: view.bounds.width)
        }
        if result != .running {
            animator.stop()
            transition = nil
            coordinator.setMinimumWidth(minimumContentWidth)
        }
        applyPaneFrames()
        window?.displayIfNeeded()
    }

    private func attach(to newWindow: NSWindow?) {
        guard newWindow !== window else { return }
        if isTransitioning { advanceTransition(to: 1) }
        coordinator.attach(to: newWindow) { [weak self] in self?.applyPaneFrames() }
        containerResized(to: view.bounds.size)
        coordinator.setMinimumWidth(minimumContentWidth)
    }

    private func containerResized(to size: NSSize) {
        guard size.width > 0 else { return }
        if !isTransitioning, size.width != layout.contentWidth {
            layout.resizeContent(to: size.width)
        }
        applyPaneFrames()
    }

    private func applyPaneFrames() {
        guard isViewLoaded else { return }
        let height = view.bounds.height
        let dividerWidth = WorkspaceLayout.dividerWidth
        navigator.isHidden = navigatorExtent <= 0
        navigatorDivider.isHidden = navigator.isHidden
        let navigatorWidth = max(0, navigatorExtent - dividerWidth)
        navigator.frame = NSRect(x: 0, y: 0, width: navigatorWidth, height: height)
        navigatorDivider.frame = NSRect(x: navigatorWidth - 3, y: 0, width: dividerWidth + 6, height: height)
        // Only the pane backgrounds extend under the toolbar. Keep the reading
        // viewport inside the unobscured native content area.
        let contentArea = window.map { view.convert($0.contentLayoutRect, from: nil).intersection(view.bounds) }
            ?? view.bounds
        let editorFrame = NSRect(x: navigatorExtent, y: contentArea.minY,
                                 width: layout.editorWidth, height: contentArea.height)
        if editorView.frame != editorFrame { editorView.frame = editorFrame }
        inspector.isHidden = inspectorExtent <= 0
        inspectorDivider.isHidden = inspector.isHidden
        inspectorDivider.frame = NSRect(x: editorFrame.maxX - 3, y: 0, width: dividerWidth + 6, height: height)
        inspector.frame = NSRect(x: editorFrame.maxX + dividerWidth, y: 0,
                                 width: max(0, inspectorExtent - dividerWidth), height: height)
    }

    private func dragDivider(_ pane: WorkspacePane, recognizer: NSPanGestureRecognizer) {
        guard !isTransitioning else { return }
        switch recognizer.state {
        case .began, .changed, .ended:
            if recognizer.state == .began { dividerStart = layout }
            guard var target = dividerStart else { return }
            target.resizePane(pane, translation: recognizer.translation(in: view).x)
            layout = target
            applyPaneFrames()
            coordinator.setMinimumWidth(minimumContentWidth)
            if recognizer.state == .ended { dividerStart = nil }
        case .cancelled: dividerStart = nil
        default: break
        }
    }
}
