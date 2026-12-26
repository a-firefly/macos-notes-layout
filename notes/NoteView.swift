import SwiftUI

struct NoteView: View {
    static let minimumWidth: CGFloat = 400
    static let maximumWidth: CGFloat = 800

    var body: some View {
        Text(Self.demoContent)
            .font(.system(size: 15))
            .foregroundStyle(.primary)
            .lineSpacing(5)
            .textSelection(.enabled)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(24)
            .frame(minWidth: Self.minimumWidth, maxWidth: Self.maximumWidth, alignment: .topLeading)
            .background(.white)
            .overlay {
                Rectangle()
                    .strokeBorder(.green, lineWidth: 1)
            }
            .accessibilityIdentifier("noteView")
    }

    private static let demoContent: String = {
        guard let url = Bundle.main.url(forResource: "demo", withExtension: "md") else {
            return "无法找到 demo.md"
        }

        do {
            return try String(contentsOf: url, encoding: .utf8)
        } catch {
            return "无法读取 demo.md：\(error.localizedDescription)"
        }
    }()
}

#Preview {
    ScrollView {
        NoteView()
            .padding(40)
            .frame(maxWidth: .infinity)
    }
    .frame(width: 800, height: 600)
}
