import SwiftUI

struct SidebarView: View {
    @EnvironmentObject var state: AppState

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()
            SessionListView()
            Divider()
            footer
        }
        .frame(width: 280)
        .background(Theme.color(Theme.bgDark))
        .overlay(alignment: .trailing) {
            Rectangle()
                .fill(state.sidebarFocused ? Theme.color(Theme.blue) : Color.clear)
                .frame(width: 2)
        }
    }

    private var header: some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                Button {
                    state.toggleSidebar()
                } label: {
                    Image(systemName: "sidebar.left")
                }
                .buttonStyle(.plain)
                .help("Hide sidebar")

                Picker("", selection: Binding(
                    get: { state.selectedTab },
                    set: { state.switchTab($0) }
                )) {
                    ForEach(SidebarTab.allCases) { tab in
                        Text(tab == .claude ? "Claude" : "tmux").tag(tab)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
            }

            Button {
                state.showNewSheet = true
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "plus.circle.fill")
                    Text("New Claude Session")
                }
                .frame(maxWidth: .infinity)
            }
            .controlSize(.large)
            .keyboardShortcut("n", modifiers: .command)
            .help("Start a new named Claude session (\u{2318}N)")
        }
        .padding(10)
    }

    private var footer: some View {
        HStack(spacing: 10) {
            Button {
                state.refresh()
            } label: {
                Image(systemName: "arrow.clockwise")
            }
            .buttonStyle(.plain)
            .help("Refresh")

            Spacer()

            Text("\u{2191}\u{2193} navigate  \u{21A9} open  \u{2318}` focus")
                .font(.system(size: 10))
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }
}
