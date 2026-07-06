import SwiftUI

struct PaneGridView: View {
    @EnvironmentObject var state: AppState

    var body: some View {
        Group {
            switch state.panes.count {
            case 0:
                emptyState
            case 1:
                cell(state.panes[0])
            case 2:
                HStack(spacing: dividerSpacing) {
                    cell(state.panes[0])
                    cell(state.panes[1])
                }
            case 3:
                VStack(spacing: dividerSpacing) {
                    HStack(spacing: dividerSpacing) {
                        cell(state.panes[0])
                        cell(state.panes[1])
                    }
                    cell(state.panes[2])
                }
            default:
                VStack(spacing: dividerSpacing) {
                    HStack(spacing: dividerSpacing) {
                        cell(state.panes[0])
                        cell(state.panes[1])
                    }
                    HStack(spacing: dividerSpacing) {
                        cell(state.panes[2])
                        cell(state.panes[3])
                    }
                }
            }
        }
        .padding(dividerSpacing)
        .background(Theme.color(Theme.bg))
    }

    private let dividerSpacing: CGFloat = 6

    private var emptyState: some View {
        VStack(spacing: 10) {
            Image(systemName: "terminal")
                .font(.system(size: 40, weight: .light))
                .foregroundStyle(.secondary)
            Text("Select a session and press Return,\nor press \u{2318}N for a new one.")
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func cell(_ pane: TerminalPane) -> some View {
        let focused = state.focusedPaneID == pane.id && !state.sidebarFocused
        return TerminalPaneView(
            pane: pane,
            isFocused: focused,
            onClose: { id in state.closePane(id) },
            onRegister: { id, view in state.registerPaneView(id, view) }
        )
        .id(pane.id)
        .overlay(alignment: .topTrailing) {
            Button {
                state.closePane(pane.id)
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
            .padding(6)
            .help("Close pane")
        }
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .strokeBorder(focused ? Theme.color(Theme.blue) : Theme.color(Theme.border),
                              lineWidth: focused ? 2 : 1)
        )
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .contentShape(Rectangle())
        .onTapGesture {
            state.focusedPaneID = pane.id
            state.sidebarFocused = false
        }
    }
}
