import AppKit
import SwiftUI

struct ContentView: View {
    @State private var workspace = WorkspaceViewController()
    @State private var searchText = ""
    @State private var toolbarOrigin = ToolbarLayout.initialOrigin

    var body: some View {
        let toolbar = ToolbarLayout(width: workspace.displayedContentWidth,
                                    navigator: workspace.navigatorExtent,
                                    inspector: workspace.inspectorExtent,
                                    origin: toolbarOrigin)
        WorkspaceView(controller: workspace)
            .frame(minWidth: workspace.minimumContentWidth, minHeight: 480)
            .ignoresSafeArea(.container)
            .toolbarBackgroundVisibility(.hidden, for: .windowToolbar)
            .toolbar(removing: .title)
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

                ToolbarItem(placement: .navigation) {
                    ZStack(alignment: .leading) {
                        ToolbarSearchField(text: $searchText,
                                           showsPaneBackgrounds: workspace.showsToolbarPaneBackgrounds,
                                           leftWidth: max(0, workspace.navigatorExtent - WorkspaceLayout.dividerWidth),
                                           rightWidth: max(0, workspace.inspectorExtent - WorkspaceLayout.dividerWidth))
                            .frame(width: toolbar.searchWidth, height: 22)
                            .padding(.leading, toolbar.searchLeading)

                        if toolbar.showsHistory {
                            EditorLocationToolbar(showsTitle: toolbar.showsTitle)
                                .padding(.leading, toolbar.historyLeading)
                        }
                    }
                    .fixedSize()
                    .background { ToolbarOriginReader { toolbarOrigin = $0 } }
                }
                .sharedBackgroundVisibility(.hidden)

                ToolbarSpacer(.flexible, placement: .primaryAction)

                ToolbarItem(placement: .primaryAction) {
                    HStack(spacing: toolbar.detailsTrailing) {
                        if toolbar.showsDetails {
                            Button {} label: {
                                Label("查看详情", systemImage: "info.circle")
                                    .frame(width: ToolbarLayout.detailsWidth, height: 24)
                                    .contentShape(Rectangle())
                            }
                            .labelStyle(.iconOnly)
                            .buttonStyle(.plain)
                            .glassEffect(.regular, in: .capsule)
                            .help("查看详情")
                            .accessibilityIdentifier("showDetails")
                        }

                        Button {
                            workspace.toggle(.inspector)
                        } label: {
                            Label(workspace.layout.inspectorVisible ? "隐藏检查器" : "显示检查器", systemImage: "sidebar.right")
                                .frame(width: ToolbarLayout.toggleWidth, height: 24)
                                .contentShape(Rectangle())
                        }
                        .labelStyle(.iconOnly)
                        .buttonStyle(.plain)
                        .glassEffect(.regular, in: .capsule)
                        .help(workspace.toggleHelp(.inspector))
                        .disabled(!workspace.canToggle(.inspector))
                        .accessibilityIdentifier("toggleInspector")
                    }
                    .fixedSize()
                }
                .sharedBackgroundVisibility(.hidden)
            }
            .controlSize(.small)
            .preferredColorScheme(.light)
    }
}

/// Search and history use the navigation item’s origin. Details align from the right.
struct ToolbarLayout {
    static let toggleWidth: CGFloat = 36
    static let detailsWidth: CGFloat = 34
    static let historyButtonWidth: CGFloat = 44
    static let separatorWidth: CGFloat = 1
    static let historyWidth = historyButtonWidth * 2 + separatorWidth

    // Compact macOS toolbar metrics in points. The first layout uses an
    // estimate until ToolbarOriginReader reports the native leading items.
    static let initialOrigin: CGFloat = 140
    private static let trailingMargin: CGFloat = 4
    private static let flexibleSpacerReserve: CGFloat = 68
    private static let readerInset: CGFloat = 8
    static let titleWidth: CGFloat = 48

    let historyLeading: CGFloat
    let detailsTrailing: CGFloat
    let searchLeading: CGFloat
    let searchWidth: CGFloat
    let showsHistory: Bool
    let showsTitle: Bool
    let showsDetails: Bool

    init(width: CGFloat, navigator: CGFloat, inspector: CGFloat, origin: CGFloat) {
        let toggleExtent = Self.toggleWidth + Self.trailingMargin
        let toggleLeading = width - origin - toggleExtent
        historyLeading = max(0, navigator + Self.readerInset - origin)
        detailsTrailing = max(12, inspector + Self.readerInset - toggleExtent)
        let detailsLeading = toggleLeading - detailsTrailing - Self.detailsWidth
        let center = (width + navigator - inspector) / 2 - origin
        let gap: CGFloat = 10
        let minimum: CGFloat = 120
        let left = center - historyLeading - gap
        let right = detailsLeading - center - Self.flexibleSpacerReserve
        showsDetails = right >= minimum / 2
        showsHistory = left >= minimum / 2 + Self.historyWidth
        showsTitle = left >= minimum / 2 + Self.historyWidth + Self.titleWidth
        let occupied = (showsHistory ? Self.historyWidth : 0) + (showsTitle ? Self.titleWidth : 0)
        let radius = min(left - occupied, showsDetails ? right : toggleLeading - center - Self.flexibleSpacerReserve)
        searchWidth = min(240, max(minimum, 2 * radius))
        searchLeading = center - searchWidth / 2
    }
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
