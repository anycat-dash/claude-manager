import SwiftUI
import SwiftTerm
import AppKit

/// Defers the process launch until the view has a real (laid-out) size. Starting
/// the PTY at a zero/placeholder size makes tmux draw into a wrongly-sized buffer
/// and then resize, leaving black cells in the scrollback — the "black on scroll
/// up" artifact. Launching on first non-trivial layout avoids that.
final class PaneTerminalView: LocalProcessTerminalView {
    var startProcessOnce: (() -> Void)?
    private var didStart = false

    override func layout() {
        super.layout()
        // Wait for a real, in-window size before launching. Starting at a
        // zero/transient size makes tmux paint a wrongly-sized screen that then
        // resizes, leaving blank rows in the scrollback ("black on scroll up").
        guard !didStart, window != nil, bounds.width > 40, bounds.height > 40 else { return }
        didStart = true
        startProcessOnce?()
        startProcessOnce = nil
    }

    // SwiftTerm's CG renderer only repaints rows intersecting the invalidated
    // rect (see AppleTerminalView "TODO: this should not render any lines outside
    // the dirtyRect"). When tmux scrolls the alternate screen, the partial
    // invalidation leaves stale/black cells behind. Promoting every invalidation
    // to the full bounds forces a complete repaint and removes the artifact.
    override func setNeedsDisplay(_ invalidRect: NSRect) {
        super.setNeedsDisplay(bounds)
    }
}

struct TerminalPaneView: NSViewRepresentable {
    let pane: TerminalPane
    var isFocused: Bool
    var onClose: @MainActor (UUID) -> Void
    var onRegister: @MainActor (UUID, NSView) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(paneID: pane.id, onClose: onClose)
    }

    func makeNSView(context: Context) -> LocalProcessTerminalView {
        let term = PaneTerminalView(frame: .zero)
        term.font = FontRegistrar.terminalFont()
        term.processDelegate = context.coordinator
        Theme.apply(to: term)

        let executable = pane.executable
        let args = pane.args
        term.startProcessOnce = { [weak term] in
            guard let term else { return }
            var env = Terminal.getEnvironmentVariables(termName: "xterm-256color")
            env.append("LANG=en_US.UTF-8")
            term.startProcess(executable: executable, args: args, environment: env)
        }
        onRegister(pane.id, term)
        return term
    }

    func updateNSView(_ nsView: LocalProcessTerminalView, context: Context) {
        let coordinator = context.coordinator
        // Only seize keyboard focus on the rising edge (when this pane becomes
        // focused), not on every SwiftUI re-render. Otherwise an arrow-key press
        // in the sidebar re-renders the grid and the focused pane immediately
        // steals focus back, making list navigation flaky.
        if isFocused {
            if !coordinator.appliedFocus, let window = nsView.window {
                if window.firstResponder !== nsView {
                    window.makeFirstResponder(nsView)
                }
                coordinator.appliedFocus = true
            }
        } else {
            coordinator.appliedFocus = false
        }
    }

    final class Coordinator: NSObject, LocalProcessTerminalViewDelegate {
        let paneID: UUID
        let onClose: @MainActor (UUID) -> Void
        var appliedFocus = false

        init(paneID: UUID, onClose: @escaping @MainActor (UUID) -> Void) {
            self.paneID = paneID
            self.onClose = onClose
        }

        func sizeChanged(source: LocalProcessTerminalView, newCols: Int, newRows: Int) {}
        func setTerminalTitle(source: LocalProcessTerminalView, title: String) {}
        func hostCurrentDirectoryUpdate(source: TerminalView, directory: String?) {}

        func processTerminated(source: TerminalView, exitCode: Int32?) {
            let id = paneID
            let close = onClose
            Task { @MainActor in close(id) }
        }
    }
}
