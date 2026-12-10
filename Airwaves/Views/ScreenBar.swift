import SwiftUI

/// Each screen's own top row, so its padding is ours instead of the system toolbar's.
struct ScreenBar<Leading: View, Trailing: View>: View {
    let title: String
    @ViewBuilder var leading: Leading
    @ViewBuilder var trailing: Trailing

    var body: some View {
        // One row when it fits; otherwise actions drop to a second row instead of squashing.
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 12) {
                titleText
                leading
                Spacer(minLength: 12)
                trailing
            }
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 12) {
                    titleText
                    leading
                }
                HStack(spacing: 12) {
                    Spacer(minLength: 0)
                    trailing
                }
            }
        }
        .padding(.horizontal, 28)
        .padding(.top, 16)
        .padding(.bottom, 12)
        .background(Theme.windowBackground)
    }

    private var titleText: some View {
        Text(title).font(.system(size: 15, weight: .semibold)).foregroundStyle(Theme.ink).fixedSize()
    }
}

extension ScreenBar where Leading == EmptyView, Trailing == EmptyView {
    init(title: String) {
        self.init(title: title, leading: { EmptyView() }, trailing: { EmptyView() })
    }
}

extension ScreenBar where Leading == EmptyView {
    init(title: String, @ViewBuilder trailing: () -> Trailing) {
        self.init(title: title, leading: { EmptyView() }, trailing: trailing)
    }
}

struct SearchField: View {
    let prompt: String
    @Binding var text: String

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
            TextField(prompt, text: $text).textFieldStyle(.plain)
            if !text.isEmpty {
                Button("Clear", systemImage: "xmark.circle.fill") { text = "" }
                    .buttonStyle(.borderless)
                    .labelStyle(.iconOnly)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .frame(width: 240)
        .background(.quaternary, in: RoundedRectangle(cornerRadius: 7))
    }
}
