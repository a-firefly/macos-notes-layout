import AppKit
import Observation

/// Owns one transition. AppKit may round frames, so compare each new frame
/// with the last frame AppKit actually applied.
@MainActor
@Observable
final class WorkspacePaneAnimator {
    let original: WorkspaceLayout
    private let target: WorkspaceLayout
    private let startWidth: CGFloat
    @ObservationIgnored private var lastWidth: CGFloat
    @ObservationIgnored private var timer: Timer?
    private var fraction: CGFloat = 0

    init(original: WorkspaceLayout, target: WorkspaceLayout, startWidth: CGFloat) {
        self.original = original
        self.target = target
        self.startWidth = startWidth
        lastWidth = startWidth
    }

    func start(duration: TimeInterval, tick: @escaping @MainActor (Double) -> Void) {
        let start = ProcessInfo.processInfo.systemUptime
        let timer = Timer(timeInterval: 1.0 / 60, repeats: true) { [weak self] timer in
            MainActor.assumeIsolated {
                guard self != nil else {
                    timer.invalidate()
                    return
                }
                tick((ProcessInfo.processInfo.systemUptime - start) / duration)
            }
        }
        self.timer = timer
        RunLoop.main.add(timer, forMode: .common)
    }

    func stop() {
        timer?.invalidate()
        timer = nil
    }

    private func interpolate(_ start: CGFloat, _ end: CGFloat) -> CGFloat {
        start + (end - start) * fraction
    }

    var navigatorExtent: CGFloat { interpolate(original.navigatorExtent, target.navigatorExtent) }
    var inspectorExtent: CGFloat { interpolate(original.inspectorExtent, target.inspectorExtent) }

    // Fill the smaller window first. Once the note reaches its minimum margins,
    // the remaining pane width moves the right edge. Closing retraces the same path.
    var editorWidth: CGFloat {
        let minimum = min(original.editorWidth, target.editorWidth)
        let base = min(original.contentWidth, target.contentWidth)
        return max(minimum, base - (navigatorExtent + inspectorExtent))
    }

    var contentWidth: CGFloat {
        if original.contentWidth == target.contentWidth { return original.contentWidth }
        return navigatorExtent + editorWidth + inspectorExtent
    }

    func restoreWidth(in window: NSWindow) {
        var frame = window.frame
        guard frame.width == lastWidth, frame.width != startWidth else { return }
        frame.size.width = startWidth
        window.setFrame(frame, display: false, animate: false)
    }

    enum Result { case running, completed, resized, rejected }

    func advance(to progress: Double, window: NSWindow) -> Result {
        // Only animate width. A user move or height change remains in effect.
        var frame = window.frame
        guard frame.width == lastWidth else { return .resized }

        let t = min(1, max(0, progress))
        fraction = t * t * (3 - 2 * t)
        frame.size.width = startWidth + (contentWidth - original.contentWidth)
        if frame.width != lastWidth {
            window.setFrame(frame, display: false, animate: false)
        }
        lastWidth = window.frame.width
        guard t == 1 else { return .running }
        guard abs(window.contentRect(forFrameRect: window.frame).width - target.contentWidth) <= 0.5 else {
            restoreWidth(in: window)
            return .rejected
        }
        return .completed
    }
}
