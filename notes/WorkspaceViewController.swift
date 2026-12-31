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
    private var switchingFullScreen = false
    private var windowedLayout: WorkspaceLayout?
    @ObservationIgnored private let viewport = NoteViewport()
    @ObservationIgnored private var applyingWindowFrame = false
    @ObservationIgnored private var pendingScrollerWidth: CGFloat?
    @ObservationIgnored private let reduceMotion: Bool?

    // AppKit moves the toolbar to a separate window during the animation.
    // The windowed snapshot spans both transitions, including before the editor resizes.
    var showsToolbarPaneBackgrounds: Bool { windowedLayout != nil }
    var navigatorExtent: CGFloat { transition?.navigatorExtent ?? layout.navigatorExtent }
    var inspectorExtent: CGFloat { transition?.inspectorExtent ?? layout.inspectorExtent }
    private var editorWidth: CGFloat { transition?.editorWidth ?? layout.editorWidth }

    @ObservationIgnored private let editorController: NSViewController
    @ObservationIgnored private let navigator = WorkspacePanel(label: "笔记导航器", identifier: "navigator")
    @ObservationIgnored private let inspector = WorkspacePanel(label: "检查器", identifier: "inspector")
    @ObservationIgnored private let navigatorDivider = WorkspaceDivider()
    @ObservationIgnored private let inspectorDivider = WorkspaceDivider()
    @ObservationIgnored private var dividerStart: WorkspaceLayout?
    @ObservationIgnored private let animationDuration: TimeInterval

    var editorView: NSView { editorController.view }
    var displayedContentWidth: CGFloat { transition?.contentWidth ?? layout.contentWidth }
    var isTransitioning: Bool { transition != nil }
    var minimumContentWidth: CGFloat {
        guard let transition else { return layout.minimumContentWidth }
        return min(transition.original.minimumContentWidth, layout.minimumContentWidth)
    }

    init(layout: WorkspaceLayout? = nil, editor: NSViewController? = nil,
         animationDuration: TimeInterval = 0.22,
         reduceMotion: Bool? = nil,
         screenFrame: @escaping @MainActor (NSWindow) -> NSRect? = { $0.screen?.visibleFrame }) {
        let layout = layout ?? WorkspaceLayout()
        self.layout = layout
        self.animationDuration = animationDuration
        self.reduceMotion = reduceMotion
        coordinator = WorkspaceWindowCoordinator(screenFrame: screenFrame)
        editorController = editor ?? NSHostingController(rootView: NoteBodyView(viewport: viewport))
        super.init(nibName: nil, bundle: nil)
        viewport.onScrollerWidthChange = { [weak self] width in
            self?.scrollerWidthChanged(width)
        }
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func loadView() {
        let container = WorkspaceContainer(frame: NSRect(x: 0, y: 0, width: layout.contentWidth, height: 600))
        container.onResize = { [weak self] size, widthChanged in
            self?.containerResized(to: size, widthChanged: widthChanged)
        }
        container.onWindowDetach = { [weak self] in self?.coordinator.unlockInteraction() }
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

    private func targetLayout(for pane: WorkspacePane) -> WorkspaceLayout? {
        guard !switchingFullScreen, !isTransitioning else { return nil }
        let target = layout.toggling(pane)
        if layout.isVisible(pane) || fits(target) { return target }

        // Try replacing the opposite pane atomically, keeping the same note baseline.
        let other: WorkspacePane = pane == .navigator ? .inspector : .navigator
        guard layout.isVisible(other) else { return nil }
        let replacement = target.toggling(other)
        return fits(replacement) ? replacement : nil
    }

    private func fits(_ target: WorkspaceLayout) -> Bool {
        if layout.fullScreenNoteWidth != nil { return target.fitsFullScreen }
        return coordinator.fits(target)
    }

    func canToggle(_ pane: WorkspacePane) -> Bool {
        targetLayout(for: pane) != nil
    }

    func toggleHelp(_ pane: WorkspacePane) -> String {
        if isTransitioning { return "正在切换侧栏" }
        if switchingFullScreen { return "正在切换全屏模式" }
        guard let target = targetLayout(for: pane) else {
            return "可用空间不足，无法在保持正文宽度时展开侧栏"
        }
        if layout.navigatorVisible && !target.navigatorVisible && pane == .inspector {
            return "显示检查器并收起导航器"
        }
        if layout.inspectorVisible && !target.inspectorVisible && pane == .navigator {
            return "显示导航器并收起检查器"
        }
        switch pane {
        case .navigator: return layout.navigatorVisible ? "隐藏导航器" : "显示导航器"
        case .inspector: return layout.inspectorVisible ? "隐藏检查器" : "显示检查器"
        }
    }

    /// Returns the final result for synchronous changes, or whether animation started.
    @discardableResult
    func toggle(_ pane: WorkspacePane) -> Bool {
        coordinator.refresh()
        guard let target = targetLayout(for: pane) else { return false }
        loadViewIfNeeded()
        guard let window else {
            layout = target
            applyPaneFrames()
            return true
        }

        let animator = WorkspacePaneAnimator(original: layout, target: target, startFrame: window.frame,
                                             targetX: coordinator.originX(for: target))
        transition = animator
        layout = target
        coordinator.setMinimumWidth(minimumContentWidth)
        if animationDuration > 0, !(reduceMotion ?? NSWorkspace.shared.accessibilityDisplayShouldReduceMotion) {
            coordinator.lockInteraction()
            animator.start(duration: animationDuration) { [weak self] in self?.advanceTransition(to: $0) }
            return true
        }
        advanceTransition(to: 1)
        return layout.isVisible(pane) == target.isVisible(pane)
    }

    /// Tests drive the same frames as the timer.
    func advanceTransition(to progress: Double) {
        guard let animator = transition else { return }
        if let window, layout.contentWidth > animator.original.contentWidth,
           !coordinator.fits(layout, at: animator.destinationX(in: window)) {
            cancelTransition(restoreWindow: true)
            return
        }
        // setFrame synchronously triggers both container resize and contentLayoutRect KVO.
        // Apply the resulting geometry once, after AppKit has settled on a frame.
        applyingWindowFrame = true
        let result = window.map { animator.advance(to: progress, window: $0) } ?? .rejected
        applyingWindowFrame = false
        guard transition === animator else { return }
        switch result {
        case .running: break
        case .completed:
            if layout.fullScreenNoteWidth == nil {
                coordinator.recordPlacement(from: animator.startFrame, movedExternally: animator.movedExternally)
            }
        case .rejected: layout = animator.original
        case .resized:
            if view.bounds.width < layout.minimumContentWidth { layout = animator.original }
            layout.resizeContent(to: view.bounds.width)
        }
        if result != .running { finishTransition() }
        applyPaneFrames()
        window?.displayIfNeeded()
    }

    private func finishTransition() {
        transition?.stop()
        coordinator.unlockInteraction()
        transition = nil
        if let width = pendingScrollerWidth {
            pendingScrollerWidth = nil
            scrollerWidthChanged(width)
        }
        coordinator.setMinimumWidth(minimumContentWidth)
    }

    private func cancelTransition(restoreWindow: Bool) {
        guard let animator = transition else { return }
        layout = animator.original
        if restoreWindow, let window {
            if animator.wasResizedExternally(in: window) {
                layout.resizeContent(to: view.bounds.width)
            } else {
                animator.restoreFrame(in: window)
            }
        }
        finishTransition()
        applyPaneFrames()
    }

    private func attach(to newWindow: NSWindow?) {
        guard newWindow !== window else { return }
        let interrupted = isTransitioning
        cancelTransition(restoreWindow: false)
        if let windowedLayout { layout = windowedLayout }
        windowedLayout = nil
        switchingFullScreen = false
        dividerStart = nil
        coordinator.attach(to: newWindow, onContentLayout: { [weak self] in
            self?.applyPaneFrames()
        }, onWindowEvent: { [weak self] name in
            self?.handleWindowEvent(name)
        })
        if newWindow == nil {
            // Do not write a final animation frame to the departing window or
            // let a transient width become the new baseline on remount.
            if interrupted { view.setFrameSize(NSSize(width: layout.contentWidth, height: view.bounds.height)) }
            return
        }
        if newWindow?.styleMask.contains(.fullScreen) == true {
            windowedLayout = layout
            layout.enterFullScreen(width: view.bounds.width)
        }
        containerResized(to: view.bounds.size, widthChanged: true)
        coordinator.setMinimumWidth(minimumContentWidth)
    }

    private func handleWindowEvent(_ name: Notification.Name) {
        switch name {
        case NSWindow.willCloseNotification:
            cancelTransition(restoreWindow: true)
            return
        case NSWindow.willEnterFullScreenNotification:
            cancelTransition(restoreWindow: true)
            switchingFullScreen = true
            windowedLayout = layout
        case NSWindow.didEnterFullScreenNotification:
            if windowedLayout == nil { windowedLayout = layout }
            layout.enterFullScreen(width: view.bounds.width)
            switchingFullScreen = false
        case NSWindow.willExitFullScreenNotification:
            cancelTransition(restoreWindow: false)
            switchingFullScreen = true
            if let windowedLayout { layout = windowedLayout }
        case NSWindow.didExitFullScreenNotification:
            if let windowedLayout { layout = windowedLayout }
            windowedLayout = nil
            switchingFullScreen = false
            layout.resizeContent(to: view.bounds.width)
        default: return
        }
        coordinator.refresh()
        coordinator.setMinimumWidth(minimumContentWidth)
        applyPaneFrames()
    }

    private func scrollerWidthChanged(_ width: CGFloat) {
        if isTransitioning {
            pendingScrollerWidth = width
            return
        }
        guard width != layout.scrollerWidth else { return }
        windowedLayout?.updateScrollerWidth(width)
        // Drag translations are absolute from .began. Keep the snapshot's
        // gutter current so .changed and .ended cannot undo this measurement.
        dividerStart?.updateScrollerWidth(width)
        layout.updateScrollerWidth(width)
        coordinator.setMinimumWidth(minimumContentWidth)
        applyPaneFrames()
    }

    private func containerResized(to size: NSSize, widthChanged: Bool) {
        guard size.width > 0, window != nil, !applyingWindowFrame else { return }
        if widthChanged, !isTransitioning, !switchingFullScreen {
            layout.resizeContent(to: size.width)
            coordinator.setMinimumWidth(minimumContentWidth)
        }
        applyPaneFrames()
    }

    private func applyPaneFrames() {
        guard isViewLoaded, !applyingWindowFrame else { return }
        let limit = layout.fullScreenNoteWidth ?? WorkspaceLayout.noteWidths.upperBound
        if viewport.maximumWidth != limit { viewport.maximumWidth = limit }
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
                                 width: editorWidth, height: contentArea.height)
        if editorView.frame != editorFrame { editorView.frame = editorFrame }
        inspector.isHidden = inspectorExtent <= 0
        inspectorDivider.isHidden = inspector.isHidden
        inspectorDivider.frame = NSRect(x: editorFrame.maxX - 3, y: 0, width: dividerWidth + 6, height: height)
        inspector.frame = NSRect(x: editorFrame.maxX + dividerWidth, y: 0,
                                 width: max(0, inspectorExtent - dividerWidth), height: height)
    }

    private func dragDivider(_ pane: WorkspacePane, recognizer: NSPanGestureRecognizer) {
        guard !isTransitioning, !switchingFullScreen else { return }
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
