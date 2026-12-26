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
                    ToolbarSearchField(text: $searchText)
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

    func makeNSView(context: Context) -> NSSearchField {
        let searchField = NSSearchField()
        searchField.controlSize = .small
        searchField.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
        searchField.placeholderString = "搜索"
        searchField.setAccessibilityLabel("搜索笔记")
        searchField.setAccessibilityIdentifier("noteSearch")
        searchField.delegate = context.coordinator
        return searchField
    }

    func updateNSView(_ searchField: NSSearchField, context: Context) {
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
