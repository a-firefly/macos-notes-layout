import AppKit
import Observation

/// Owns one transition. AppKit may round frames, so compare each new frame
/// with the last frame AppKit actually applied.
@MainActor
@Observable
final class WorkspacePaneAnimator {
    let original: WorkspaceLayout
    private let target: WorkspaceLayout
    let startFrame: NSRect
    private let targetX: CGFloat
    @ObservationIgnored private var lastFrame: NSRect
    @ObservationIgnored private(set) var movedExternally = false
    @ObservationIgnored private var timer: Timer?
    private var fraction: CGFloat = 0

    init(original: WorkspaceLayout, target: WorkspaceLayout, startFrame: NSRect, targetX: CGFloat) {
        self.original = original
        self.target = target
        self.startFrame = startFrame
        self.targetX = targetX
        lastFrame = startFrame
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
    // grow the window. Closing retraces the same path.
    var editorWidth: CGFloat {
        if original.navigatorVisible != target.navigatorVisible && original.inspectorVisible != target.inspectorVisible {
            return interpolate(original.editorWidth, target.editorWidth)
        }
        let minimum = min(original.editorWidth, target.editorWidth)
        let base = min(original.contentWidth, target.contentWidth)
        return max(minimum, base - (navigatorExtent + inspectorExtent))
    }

    var contentWidth: CGFloat {
        if original.contentWidth == target.contentWidth { return original.contentWidth }
        return navigatorExtent + editorWidth + inspectorExtent
    }

    func destinationX(in window: NSWindow) -> CGFloat {
        movedExternally || window.frame.minX != lastFrame.minX ? window.frame.minX : targetX
    }

    func wasResizedExternally(in window: NSWindow) -> Bool {
        window.frame.width != lastFrame.width
    }

    func restoreFrame(in window: NSWindow) {
        var frame = window.frame
        guard !wasResizedExternally(in: window) else { return }
        if !movedExternally && frame.minX == lastFrame.minX { frame.origin.x = startFrame.minX }
        frame.size.width = startFrame.width
        if frame != window.frame { window.setFrame(frame, display: false, animate: false) }
    }

    enum Result { case running, completed, resized, rejected }

    func advance(to progress: Double, window: NSWindow) -> Result {
        var frame = window.frame
        guard !wasResizedExternally(in: window) else { return .resized }
        if frame.minX != lastFrame.minX { movedExternally = true }

        let t = min(1, max(0, progress))
        fraction = t * t * (3 - 2 * t)
        let delta = contentWidth - original.contentWidth
        let total = target.contentWidth - original.contentWidth
        // AppKit can round a fractional content width up to a whole point.
        // Use absolute geometry so that rounding from the previous transition
        // does not accumulate in the next open/close cycle.
        frame.size.width = window.frameRect(forContentRect: NSRect(x: 0, y: 0, width: contentWidth, height: 0)).width
        if !movedExternally, total != 0 {
            frame.origin.x = startFrame.minX + (targetX - startFrame.minX) * (delta / total)
        }
        if frame != window.frame {
            window.setFrame(frame, display: false, animate: false)
        }
        lastFrame = window.frame
        guard t == 1 else { return .running }
        // Only a fractional target can round up. A refused integer resize,
        // even by one point, must restore the previous layout.
        let actual = window.contentRect(forFrameRect: window.frame).width
        let requested = target.contentWidth
        guard actual >= requested, actual <= requested.rounded(.up) else {
            restoreFrame(in: window)
            return .rejected
        }
        return .completed
    }
}
