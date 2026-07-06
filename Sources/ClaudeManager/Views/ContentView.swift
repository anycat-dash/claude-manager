import SwiftUI
import AppKit

struct ContentView: View {
    @StateObject private var state = AppState()

    var body: some View {
        HStack(spacing: 0) {
            if state.sidebarCollapsed {
                collapsedRail
            } else {
                SidebarView()
                Divider()
            }

            PaneGridView()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background(Theme.color(Theme.bg))
        .background(WindowAccessor { state.hostWindow = $0 })
        .environmentObject(state)
        .focusedSceneObject(state)
        .tint(Theme.color(Theme.blue))
        .preferredColorScheme(.dark)
        .onAppear {
            state.bootstrap()
        }
        .sheet(isPresented: $state.showNewSheet) {
            NewSessionSheet().environmentObject(state)
        }
        .sheet(isPresented: $state.needsTmuxInstall) {
            TmuxInstallView().environmentObject(state)
        }
    }

    private var collapsedRail: some View {
        VStack {
            Button {
                state.toggleSidebar()
            } label: {
                Image(systemName: "sidebar.left")
            }
            .buttonStyle(.plain)
            .padding(.top, 12)
            .help("Show sidebar")
            Spacer()
        }
        .frame(width: 36)
        .frame(maxHeight: .infinity)
        .background(Theme.color(Theme.bgDark))
    }
}

/// Reports the hosting NSWindow once the view is in the hierarchy, so AppState
/// can scope its app-global event monitors to this window.
struct WindowAccessor: NSViewRepresentable {
    let onResolve: (NSWindow?) -> Void

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        DispatchQueue.main.async { onResolve(view.window) }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        DispatchQueue.main.async { onResolve(nsView.window) }
    }
}
