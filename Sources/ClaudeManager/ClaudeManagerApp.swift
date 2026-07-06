import SwiftUI

@main
struct ClaudeManagerApp: App {
    init() {
        FontRegistrar.registerBundledFonts()
    }

    var body: some Scene {
        WindowGroup(id: "main", for: UUID.self) { _ in
            ContentView()
                .frame(minWidth: 900, minHeight: 560)
        }
        .windowStyle(.titleBar)
        .commands { AppCommands() }
    }
}

/// App-level menu commands. `@FocusedObject` resolves to the AppState of the
/// window that currently has focus, so shortcuts act on the right window.
struct AppCommands: Commands {
    @FocusedObject private var state: AppState?
    @Environment(\.openWindow) private var openWindow

    var body: some Commands {
        CommandGroup(after: .newItem) {
            Button("New Window") { openWindow(id: "main", value: UUID()) }
                .keyboardShortcut("n", modifiers: [.command, .shift])
        }

        CommandGroup(after: .sidebar) {
            Button("Focus Sidebar") { state?.focusSidebar() }
                .keyboardShortcut("`", modifiers: .command)

            Divider()

            ForEach(1...4, id: \.self) { n in
                Button("Focus Pane \(n)") { state?.focusPane(n - 1) }
                    .keyboardShortcut(KeyEquivalent(Character("\(n)")), modifiers: .command)
            }
        }
    }
}
