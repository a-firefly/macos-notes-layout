import AppKit
import SwiftUI

struct ContentView: View {
    @State private var workspace = WorkspaceViewController()
    @State private var searchText = ""

    var body: some View {
        let toolbar = ToolbarLayout(width: workspace.displayedContentWidth)
        WorkspaceView(controller: workspace)
            .frame(minWidth: workspace.minimumContentWidth, minHeight: 480)
            .ignoresSafeArea(.container)
            .toolbarBackgroundVisibility(.hidden, for: .windowToolbar)
            .toolbar {
                ToolbarItem(placement: .navigation) {
                    Button {
                        workspace.toggle(.navigator)
                    } label: {
                        Label(workspace.layout.navigatorVisible ? "隐藏导航器" : "显示导航器", systemImage: "sidebar.left")
                    }
                    .buttonStyle(.glass)
                    .padding(.trailing, 6)
                    .help(workspace.toggleHelp(.navigator))
                    .disabled(!workspace.canToggle(.navigator))
                    .accessibilityIdentifier("toggleNavigator")
                }
                .sharedBackgroundVisibility(.hidden)

                if toolbar.showsHistory {
                    ToolbarItem(placement: .navigation) {
                        EditorLocationToolbar(editorLeadingX: workspace.navigatorExtent,
                                              maximumLeadingSpace: toolbar.maximumLeadingSpace)
                    }
                    .sharedBackgroundVisibility(.hidden)
                }

                ToolbarItem(placement: .principal) {
                    ToolbarSearchField(text: $searchText,
                                       showsPaneBackgrounds: workspace.showsToolbarPaneBackgrounds,
                                       leftWidth: max(0, workspace.navigatorExtent - WorkspaceLayout.dividerWidth),
                                       rightWidth: max(0, workspace.inspectorExtent - WorkspaceLayout.dividerWidth))
                        .frame(width: toolbar.searchWidth, height: 22)
                }

                if toolbar.showsDetails {
                    ToolbarItem(placement: .primaryAction) {
                        Button {} label: {
                            Label("查看详情", systemImage: "info.circle")
                        }
                        .buttonStyle(.glass)
                        .padding(.trailing, 10)
                        .help("查看详情")
                        .accessibilityIdentifier("showDetails")
                    }
                    .sharedBackgroundVisibility(.hidden)

                    ToolbarSpacer(.fixed, placement: .primaryAction)
                }

                ToolbarItem(placement: .primaryAction) {
                    Button {
                        workspace.toggle(.inspector)
                    } label: {
                        Label(workspace.layout.inspectorVisible ? "隐藏检查器" : "显示检查器", systemImage: "sidebar.right")
                    }
                    .buttonStyle(.glass)
                    .help(workspace.toggleHelp(.inspector))
                    .disabled(!workspace.canToggle(.inspector))
                    .accessibilityIdentifier("toggleInspector")
                }
                .sharedBackgroundVisibility(.hidden)
            }
            .controlSize(.small)
            .preferredColorScheme(.light)
    }
}

/// Keep both pane toggles and search on the toolbar before allocating space
/// for secondary controls and alignment with the editor.
private struct ToolbarLayout {
    let width: CGFloat

    var showsDetails: Bool { width >= 600 }
    var showsHistory: Bool { width >= 750 }
    var searchWidth: CGFloat { min(240, max(120, width - 450)) }
    var maximumLeadingSpace: CGFloat { max(0, width - 770) }
}

/// A native search control that stays visible in the editor's toolbar.
private struct ToolbarSearchField: NSViewRepresentable {
    @Binding var text: String
    let showsPaneBackgrounds: Bool
    let leftWidth: CGFloat
    let rightWidth: CGFloat

    // In full screen AppKit draws an opaque bar above the workspace. Use the
    // search field to locate its full-width toolbar ancestor after reparenting.
    final class SearchField: NSSearchField {
        private let left = ToolbarFill()
        private let right = ToolbarFill()
        private var widths: (CGFloat, CGFloat)?

        func setPaneWidths(_ widths: (CGFloat, CGFloat)?) {
            self.widths = widths
            updateBackdrop()
        }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            updateBackdrop()
        }

        override func layout() {
            super.layout()
            updateBackdrop()
        }

        private func updateBackdrop() {
            guard let widths, let host = toolbarHost else {
                left.removeFromSuperview()
                right.removeFromSuperview()
                return
            }
            left.place(in: host, x: 0, width: widths.0)
            right.place(in: host, x: host.bounds.width - widths.1, width: widths.1)
        }

        private var toolbarHost: NSView? {
            guard let window else { return nil }
            var ancestor = superview
            while let view = ancestor {
                if view.bounds.width >= window.frame.width - 1 {
                    // Never install fills in the window's full-height content.
                    return view.bounds.height <= 120 ? view : nil
                }
                ancestor = view.superview
            }
            return nil
        }
    }

    private final class ToolbarFill: NSView {
        override func hitTest(_ point: NSPoint) -> NSView? { nil }

        override func draw(_ dirtyRect: NSRect) {
            WorkspacePanel.background.setFill()
            bounds.fill()
        }

        func place(in host: NSView, x: CGFloat, width: CGFloat) {
            if superview !== host {
                host.addSubview(self, positioned: .below, relativeTo: nil)
            }
            frame = NSRect(x: x, y: 0, width: width, height: host.bounds.height)
        }
    }

    static func dismantleNSView(_ searchField: SearchField, coordinator: Coordinator) {
        searchField.setPaneWidths(nil)
    }

    func makeNSView(context: Context) -> SearchField {
        let searchField = SearchField()
        searchField.controlSize = .small
        searchField.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
        searchField.placeholderString = "搜索"
        searchField.setAccessibilityLabel("搜索笔记")
        searchField.setAccessibilityIdentifier("noteSearch")
        searchField.delegate = context.coordinator
        return searchField
    }

    func updateNSView(_ searchField: SearchField, context: Context) {
        searchField.setPaneWidths(showsPaneBackgrounds ? (leftWidth, rightWidth) : nil)
        if searchField.stringValue != text {
            searchField.stringValue = text
        }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(text: $text)
    }

    final class Coordinator: NSObject, NSSearchFieldDelegate {
        private var text: Binding<String>

        init(text: Binding<String>) {
            self.text = text
        }

        func controlTextDidChange(_ notification: Notification) {
            guard let searchField = notification.object as? NSSearchField else { return }
            text.wrappedValue = searchField.stringValue
        }
    }
}

#Preview {
    ContentView()
}
