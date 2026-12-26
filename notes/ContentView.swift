//
//  ContentView.swift
//  notes
//
//  Created by dev on 2026/12/26.
//

import AppKit
import SwiftUI

struct ContentView: View {
    @State private var navigatorVisibility: NavigationSplitViewVisibility = .doubleColumn
    @State private var isInspectorPresented = false
    @State private var searchText = ""

    var body: some View {
        NavigationSplitView(columnVisibility: $navigatorVisibility) {
            panelBackground
                .navigationSplitViewColumnWidth(min: 200, ideal: 280, max: 400)
                .accessibilityLabel("笔记导航器")
                .accessibilityIdentifier("navigator")
        } detail: {
            ScrollView {
                NoteView()
                    .padding(.horizontal, 40)
                    .padding(.vertical, 8)
                    .frame(maxWidth: .infinity)
            }
            .frame(minWidth: 480)
            .background(.white)
            .accessibilityLabel("笔记正文")
            .accessibilityIdentifier("noteBody")
        }
        .navigationSplitViewStyle(.balanced)
        .inspector(isPresented: $isInspectorPresented) {
            panelBackground
                .inspectorColumnWidth(min: 220, ideal: 260, max: 360)
                .accessibilityLabel("检查器")
                .accessibilityIdentifier("inspector")
        }
        .toolbar {
            ToolbarItemGroup(placement: .navigation) {
                Button {} label: {
                    Label("Previous Location", systemImage: "chevron.left")
                }
                .help("Previous Location")
                .accessibilityIdentifier("previousLocation")

                Rectangle()
                    .fill(Color(nsColor: .separatorColor))
                    .frame(width: 1, height: 14)

                Button {} label: {
                    Label("Next Location", systemImage: "chevron.right")
                }
                .help("Next Location")
                .accessibilityIdentifier("nextLocation")
                .disabled(true)
            }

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
                    withAnimation {
                        isInspectorPresented.toggle()
                    }
                } label: {
                    Label(isInspectorPresented ? "隐藏检查器" : "显示检查器", systemImage: "sidebar.right")
                }
                .buttonStyle(.glass)
                .help(isInspectorPresented ? "隐藏检查器" : "显示检查器")
                .accessibilityIdentifier("toggleInspector")
            }
            .sharedBackgroundVisibility(.hidden)
        }
        .controlSize(.small)
        .frame(minWidth: 720, minHeight: 480)
        .preferredColorScheme(.light)
    }

    private var panelBackground: some View {
        // Match the neutral gray of the navigator and inspector in UIimages.
        Color(red: 0.925, green: 0.922, blue: 0.922)
            .ignoresSafeArea()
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
