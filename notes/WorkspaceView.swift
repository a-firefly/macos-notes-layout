import SwiftUI

struct WorkspaceView: NSViewControllerRepresentable {
    let controller: WorkspaceViewController

    func makeNSViewController(context: Context) -> WorkspaceViewController {
        controller
    }

    func updateNSViewController(_ controller: WorkspaceViewController, context: Context) {
        // Keep the editor's hosting controller and root view alive across toolbar updates.
    }
}

struct NoteBodyView: View {
    var body: some View {
        ScrollView {
            NoteView()
                .padding(.horizontal, WorkspaceLayout.horizontalPadding)
                .padding(.vertical, 8)
                .frame(maxWidth: .infinity)
        }
        .background(.white)
        .accessibilityLabel("笔记正文")
        .accessibilityIdentifier("noteBody")
        .preferredColorScheme(.light)
    }
}
