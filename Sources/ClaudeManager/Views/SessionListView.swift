import SwiftUI

struct SessionListView: View {
    @EnvironmentObject var state: AppState

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 2) {
                    if state.selectedTab == .claude {
                        claudeRows
                    } else {
                        tmuxRows
                    }
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 6)
            }
            .onChange(of: state.selectedIndex) { _, idx in
                withAnimation(.easeOut(duration: 0.12)) {
                    proxy.scrollTo(rowID(idx), anchor: .center)
                }
            }
        }
    }

    @ViewBuilder private var claudeRows: some View {
        if state.claudeSessions.isEmpty {
            emptyLabel("No Claude sessions found")
        } else {
            ForEach(Array(state.claudeSessions.enumerated()), id: \.element.id) { i, session in
                row(index: i, title: session.title, subtitle: session.displayCwd,
                    detail: Self.relative(session.lastActive))
                    .onTapGesture {
                        state.selectedIndex = i
                        state.openClaude(session)
                    }
            }
        }
    }

    @ViewBuilder private var tmuxRows: some View {
        if state.tmuxSessions.isEmpty {
            emptyLabel("No live tmux sessions")
        } else {
            ForEach(Array(state.tmuxSessions.enumerated()), id: \.element.id) { i, session in
                row(index: i, title: session.name,
                    subtitle: "\(session.windows) window\(session.windows == 1 ? "" : "s")",
                    detail: session.attached ? "attached" : "")
                    .onTapGesture {
                        state.selectedIndex = i
                        state.openTmux(session)
                    }
            }
        }
    }

    private func rowID(_ index: Int) -> String {
        "\(state.selectedTab.rawValue)-\(index)"
    }

    private func row(index: Int, title: String, subtitle: String, detail: String) -> some View {
        let selected = index == state.selectedIndex
        return HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Theme.color(Theme.fg))
                    .lineLimit(1)
                Text(subtitle)
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.color(Theme.fgDark))
                    .lineLimit(1)
            }
            Spacer(minLength: 4)
            if !detail.isEmpty {
                Text(detail)
                    .font(.system(size: 10))
                    .foregroundStyle(Theme.color(Theme.comment))
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 6)
                .fill(selected ? Theme.color(Theme.blue).opacity(0.22) : Color.clear)
        )
        .contentShape(Rectangle())
        .id(rowID(index))
    }

    private func emptyLabel(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 12))
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity)
            .padding(.top, 24)
    }

    static func relative(_ date: Date) -> String {
        let f = RelativeDateTimeFormatter()
        f.unitsStyle = .abbreviated
        return f.localizedString(for: date, relativeTo: Date())
    }
}
