import AppKit
import SwiftUI

struct ContentView: View {
    @State private var workspace = WorkspaceViewController()
    @State private var searchText = ""

    var body: some View {
        WorkspaceView(controller: workspace)
            .frame(minWidth: workspace.layout.minimumContentWidth, minHeight: 480)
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

                ToolbarItem(placement: .navigation) {
                    EditorLocationToolbar(editorLeadingX: workspace.layout.editorOriginX)
                }
                .sharedBackgroundVisibility(.hidden)

                ToolbarItem(placement: .principal) {
                    ToolbarSearchField(text: $searchText)
                        .frame(minWidth: 160, idealWidth: 240, maxWidth: 320)
                        .frame(height: 22)
                }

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
