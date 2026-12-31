import AppKit
import SwiftUI

struct EditorLocationToolbar: View {
    let showsTitle: Bool

    var body: some View {
        HStack(spacing: 0) {
            HStack(spacing: 0) {
                Button {} label: {
                    Label("Previous Location", systemImage: "chevron.left")
                        .frame(width: ToolbarLayout.historyButtonWidth, height: 24)
                        .contentShape(Rectangle())
                }
                .help("Previous Location")
                .accessibilityIdentifier("previousLocation")
                Rectangle()
                    .fill(Color(nsColor: .separatorColor))
                    .frame(width: ToolbarLayout.separatorWidth, height: 14)
                Button {} label: {
                    Label("Next Location", systemImage: "chevron.right")
                        .frame(width: ToolbarLayout.historyButtonWidth, height: 24)
                        .contentShape(Rectangle())
                }
                .help("Next Location")
                .accessibilityIdentifier("nextLocation")
                .disabled(true)
            }
            .labelStyle(.iconOnly)
            .buttonStyle(.plain)
            .glassEffect(.regular, in: .capsule)
            if showsTitle {
                Text("notes")
                    .font(.headline)
                    .lineLimit(1)
                    .padding(.leading, 8)
                    .frame(width: ToolbarLayout.titleWidth, alignment: .leading)
                    .accessibilityIdentifier("workspaceTitle")
            }
        }
        .fixedSize()
    }
}

/// Use window coordinates rather than assuming a fixed width for traffic lights,
/// toolbar margins, or other leading items. Moving any ancestor updates the origin.
struct ToolbarOriginReader: NSViewRepresentable {
    let onChange: (CGFloat) -> Void

    func makeNSView(context: Context) -> TrackingView {
        TrackingView(onChange: onChange)
    }

    func updateNSView(_ view: TrackingView, context: Context) {
        view.onChange = onChange
        view.reportAfterLayout()
    }

    final class TrackingView: NSView {
        var onChange: (CGFloat) -> Void
        private var lastOriginX: CGFloat?
        private var reportPending = false

        init(onChange: @escaping (CGFloat) -> Void) {
            self.onChange = onChange
            super.init(frame: .zero)
        }

        required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            observeAncestors()
        }

        override func viewDidMoveToSuperview() {
            super.viewDidMoveToSuperview()
            observeAncestors()
        }

        private func observeAncestors() {
            NotificationCenter.default.removeObserver(self, name: NSView.frameDidChangeNotification, object: nil)
            guard window != nil else { return }
            var ancestor: NSView? = self
            while let view = ancestor {
                view.postsFrameChangedNotifications = true
                NotificationCenter.default.addObserver(self, selector: #selector(frameChanged),
                                                       name: NSView.frameDidChangeNotification, object: view)
                ancestor = view.superview
            }
            reportAfterLayout()
        }

        @objc private func frameChanged(_ notification: Notification) {
            reportAfterLayout()
        }

        func reportAfterLayout() {
            guard !reportPending else { return }
            reportPending = true
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                self.reportPending = false
                guard self.window != nil else { return }
                let originX = self.convert(self.bounds, to: nil).minX
                guard self.lastOriginX.map({ abs($0 - originX) > 0.5 }) ?? true else { return }
                self.lastOriginX = originX
                self.onChange(originX)
            }
        }

        override func hitTest(_ point: NSPoint) -> NSView? { nil }
    }
}
