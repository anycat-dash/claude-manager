import Foundation
import SwiftUI
import AppKit
import SwiftTerm

enum SidebarTab: String, CaseIterable, Identifiable {
    case claude = "Claude Sessions"
    case tmux = "tmux Sessions"
    var id: String { rawValue }
}

/// Holds a weak reference to a pane's terminal view so focus can be applied
/// imperatively (e.g. ⌘1) without waiting on a SwiftUI re-render.
final class WeakViewBox {
    weak var view: NSView?
    init(_ view: NSView) { self.view = view }
}

struct TerminalPane: Identifiable, Equatable {
    let id = UUID()
    let title: String
    let tmuxName: String
    let executable: String
    let args: [String]

    static func == (lhs: TerminalPane, rhs: TerminalPane) -> Bool { lhs.id == rhs.id }
}

@MainActor
final class AppState: ObservableObject {
    // Sidebar / lists
    @Published var selectedTab: SidebarTab = .claude
    @Published var claudeSessions: [ClaudeSession] = []
    @Published var tmuxSessions: [TmuxSession] = []
    @Published var selectedIndex: Int = 0
    @Published var sidebarCollapsed: Bool = false
    // True when keyboard focus is on the sidebar (no terminal pane focused), so
    // arrow-key list navigation is active. Drives the sidebar focus highlight.
    @Published var sidebarFocused: Bool = true

    // Panes
    @Published var panes: [TerminalPane] = []
    @Published var focusedPaneID: UUID?

    // tmux availability
    @Published var tmuxPath: String?
    @Published var needsTmuxInstall: Bool = false
    @Published var installLog: String = ""
    @Published var installing: Bool = false

    // New session sheet
    @Published var showNewSheet: Bool = false
    @Published var defaultCwd: String = FileManager.default.homeDirectoryForCurrentUser.path

    private let maxPanes = 4
    private var showingKillAlert = false
    nonisolated(unsafe) private var keyMonitor: Any?
    nonisolated(unsafe) private var scrollMonitor: Any?
    nonisolated(unsafe) private var mouseMonitor: Any?
    private var paneViews: [UUID: WeakViewBox] = [:]

    /// The window this AppState drives. Each window owns its own AppState, but
    /// the NSEvent monitors are app-global, so handlers ignore events that don't
    /// belong to this window.
    weak var hostWindow: NSWindow?

    private func ownsEvent(_ event: NSEvent) -> Bool {
        guard let hostWindow else { return false }
        return event.window === hostWindow
    }

    var controller: TmuxController? {
        tmuxPath.map { TmuxController(tmuxPath: $0) }
    }

    var currentCount: Int {
        selectedTab == .claude ? claudeSessions.count : tmuxSessions.count
    }

    deinit {
        for monitor in [keyMonitor, scrollMonitor, mouseMonitor].compactMap({ $0 }) {
            NSEvent.removeMonitor(monitor)
        }
    }

    // MARK: - Lifecycle

    func bootstrap() {
        tmuxPath = TmuxDetector.resolve()
        needsTmuxInstall = (tmuxPath == nil)
        if tmuxPath != nil {
            TmuxConfig.ensureDefaults()
            controller?.applyServerOptions()
        }
        refresh()
        installKeyMonitor()
    }

    // MARK: - Keyboard navigation

    /// Install a local key monitor for list navigation. Lives for the app's
    /// lifetime (tied to AppState, not a view) so it survives view re-renders.
    private func installKeyMonitor() {
        guard keyMonitor == nil else { return }
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            self?.handleKeyDown(event) ?? event
        }
        scrollMonitor = NSEvent.addLocalMonitorForEvents(matching: .scrollWheel) { [weak self] event in
            (self?.forwardScroll(event) ?? false) ? nil : event
        }
        // Bypass mouse reporting while Option is held so the user can make a
        // native text selection even when tmux has `mouse on`. Without this,
        // every drag is forwarded to tmux and native selection never happens.
        mouseMonitor = NSEvent.addLocalMonitorForEvents(
            matching: [.leftMouseDown, .leftMouseDragged, .leftMouseUp]
        ) { [weak self] event in
            self?.handleMouse(event)
            return event
        }
    }

    private func handleMouse(_ event: NSEvent) {
        guard ownsEvent(event) else { return }
        let term = terminalView(under: event)

        // Option held = bypass mouse reporting so the user can select text
        // natively even when tmux has `mouse on`. Always restore reporting on
        // mouse-up so a stale `false` can't silently break scroll forwarding.
        if let term {
            switch event.type {
            case .leftMouseDown, .leftMouseDragged:
                term.allowMouseReporting = !event.modifierFlags.contains(.option)
            case .leftMouseUp:
                term.allowMouseReporting = true
            default:
                break
            }
        }

        // A click outside any terminal (e.g. in the sidebar) releases the
        // terminal's keyboard focus so arrow-key list navigation works again.
        if event.type == .leftMouseDown {
            if term == nil {
                event.window?.makeFirstResponder(nil)
                sidebarFocused = true
            } else {
                sidebarFocused = false
            }
        }
    }

    /// Find the SwiftTerm view under a mouse/scroll event, if any.
    private func terminalView(under event: NSEvent) -> TerminalView? {
        guard let window = event.window else { return nil }
        let point = window.contentView?.convert(event.locationInWindow, from: nil) ?? event.locationInWindow
        var n: NSView? = window.contentView?.hitTest(point)
        while let current = n {
            if let tv = current as? TerminalView { return tv }
            n = current.superview
        }
        return nil
    }

    /// Forward a scroll-wheel event to the terminal under the pointer when its
    /// program (e.g. tmux) has mouse reporting on. SwiftTerm's own scrollWheel
    /// only scrolls local scrollback, which is a no-op on tmux's alternate
    /// screen — so without this, scrolling inside tmux panes does nothing.
    /// Returns true if the event was consumed.
    private func forwardScroll(_ event: NSEvent) -> Bool {
        guard ownsEvent(event) else { return false }
        guard event.deltaY != 0, let term = terminalView(under: event), let t = term.terminal,
              t.mouseMode != .off
        else { return false }

        let button = event.deltaY > 0 ? 4 : 5
        let flags = t.encodeButton(
            button: button, release: false,
            shift: event.modifierFlags.contains(.shift),
            meta: event.modifierFlags.contains(.option),
            control: event.modifierFlags.contains(.control)
        )
        let local = term.convert(event.locationInWindow, from: nil)
        let cols = max(1, t.cols), rows = max(1, t.rows)
        let col = min(cols - 1, max(0, Int(local.x / (term.bounds.width / CGFloat(cols)))))
        let row = min(rows - 1, max(0, Int((term.bounds.height - local.y) / (term.bounds.height / CGFloat(rows)))))
        let ticks = min(5, max(1, Int(abs(event.deltaY))))
        for _ in 0..<ticks {
            t.sendEvent(buttonFlags: flags, x: col, y: row)
        }
        return true
    }

    private func handleKeyDown(_ event: NSEvent) -> NSEvent? {
        // Key events target the key window; only the matching AppState reacts.
        guard ownsEvent(event) else { return event }
        // ⌘←/⌘→ in a focused terminal: jump to line start/end. SwiftTerm otherwise
        // maps these to word-motion, so we intercept and send emacs-style
        // Ctrl-A / Ctrl-E, which shells and Claude's input box both honor.
        if event.modifierFlags.contains(.command),
           event.keyCode == 123 || event.keyCode == 124,
           let term = Self.focusedTerminalView() {
            term.send([event.keyCode == 123 ? 0x01 : 0x05])
            return nil
        }
        // Let modifier shortcuts (⌘N, ⌘1-4, ⌘`) and sheet input through.
        if event.modifierFlags.contains(.command) { return event }
        if showNewSheet || needsTmuxInstall || showingKillAlert { return event }
        // When a terminal pane has focus, keys belong to the terminal.
        if Self.isTerminalFocused() { return event }

        switch event.keyCode {
        case 126: // up arrow
            moveSelection(-1)
            return nil
        case 125: // down arrow
            moveSelection(1)
            return nil
        case 123: // left arrow
            switchTabBy(-1)
            return nil
        case 124: // right arrow
            switchTabBy(1)
            return nil
        case 36, 76: // return, keypad enter
            openSelected()
            return nil
        case 51, 117: // delete (backspace), forward delete
            requestKillSelected()
            return nil
        default:
            return event
        }
    }

    private static func isTerminalFocused() -> Bool {
        focusedTerminalView() != nil
    }

    /// The TerminalView that currently holds keyboard focus, if any.
    private static func focusedTerminalView() -> TerminalView? {
        var node = NSApp.keyWindow?.firstResponder as? NSView
        while let current = node {
            if let term = current as? TerminalView { return term }
            node = current.superview
        }
        return nil
    }

    func refresh() {
        claudeSessions = ClaudeSessionLoader.load(limit: 15)
        tmuxSessions = controller?.listSessions() ?? []
        clampSelection()
    }

    // MARK: - Selection / navigation

    func moveSelection(_ delta: Int) {
        guard currentCount > 0 else { return }
        selectedIndex = max(0, min(currentCount - 1, selectedIndex + delta))
    }

    private func clampSelection() {
        selectedIndex = max(0, min(max(currentCount - 1, 0), selectedIndex))
    }

    func switchTab(_ tab: SidebarTab) {
        selectedTab = tab
        if tab == .tmux {
            tmuxSessions = controller?.listSessions() ?? []
        }
        clampSelection()
    }

    /// Move to the adjacent sidebar tab (left/right arrow when sidebar focused).
    func switchTabBy(_ delta: Int) {
        let tabs = SidebarTab.allCases
        guard let i = tabs.firstIndex(of: selectedTab) else { return }
        let next = max(0, min(tabs.count - 1, i + delta))
        if next != i { switchTab(tabs[next]) }
    }

    func toggleSidebar() {
        withAnimation(.easeInOut(duration: 0.18)) { sidebarCollapsed.toggle() }
    }

    /// Move keyboard focus to the sidebar (expanding it first if collapsed) by
    /// releasing the terminal's first-responder status, so arrow-key list
    /// navigation takes over.
    func focusSidebar() {
        if sidebarCollapsed {
            withAnimation(.easeInOut(duration: 0.18)) { sidebarCollapsed = false }
        }
        NSApp.keyWindow?.makeFirstResponder(nil)
        sidebarFocused = true
    }

    // MARK: - Opening sessions

    func openSelected() {
        switch selectedTab {
        case .claude:
            guard claudeSessions.indices.contains(selectedIndex) else { return }
            openClaude(claudeSessions[selectedIndex])
        case .tmux:
            guard tmuxSessions.indices.contains(selectedIndex) else { return }
            openTmux(tmuxSessions[selectedIndex])
        }
    }

    // MARK: - Killing tmux sessions

    /// Ask to kill the selected tmux session (only on the tmux tab). Presented as
    /// a native NSAlert sheet so Enter/Escape are handled reliably (SwiftUI's
    /// confirmationDialog competes with our global key monitor and was flaky).
    func requestKillSelected() {
        guard selectedTab == .tmux, tmuxSessions.indices.contains(selectedIndex),
              !showingKillAlert, let window = NSApp.keyWindow else { return }
        let session = tmuxSessions[selectedIndex]
        showingKillAlert = true

        // Present on the next runloop tick: this is called from inside the global
        // key-event monitor. runModal() runs its own loop where the alert is the
        // key window, so Enter reliably triggers the default button (beginSheetModal
        // left the sheet without key focus and Enter did nothing).
        Task { @MainActor in
            _ = window
            NSApp.activate(ignoringOtherApps: true)

            let alert = NSAlert()
            alert.messageText = "Kill tmux session \u{201C}\(session.name)\u{201D}?"
            alert.informativeText = "This will terminate the session and any running processes inside it."
            alert.alertStyle = .warning
            // Don't set hasDestructiveAction: it removes the button as the window's
            // Return-triggered default (Apple avoids destructive defaults), which
            // blocked Enter from confirming. First button is the default.
            alert.addButton(withTitle: "Kill Session").keyEquivalent = "\r"
            alert.addButton(withTitle: "Cancel").keyEquivalent = "\u{1b}" // Escape

            let response = alert.runModal()
            self.showingKillAlert = false
            if response == .alertFirstButtonReturn {
                self.killSession(session)
            }
            self.restoreSidebarFocus()
        }
    }

    private func killSession(_ session: TmuxSession) {
        guard let controller else { return }
        controller.killSession(session.name)
        // Close any open pane attached to the killed session.
        if let pane = panes.first(where: { $0.tmuxName == session.name }) {
            closePane(pane.id)
        }
        refresh()
    }

    /// Return keyboard focus to the sidebar after a modal dismisses. Deferred to
    /// the next runloop tick because the sheet tears down its own first responder
    /// as it closes, which would otherwise clobber this.
    private func restoreSidebarFocus() {
        Task { @MainActor in
            NSApp.keyWindow?.makeFirstResponder(nil)
            sidebarFocused = true
        }
    }

    func openClaude(_ session: ClaudeSession) {
        guard let controller else { needsTmuxInstall = true; return }
        let name = controller.resumeName(for: session)
        if focusExistingPane(named: name) { return }
        _ = controller.prepareResume(session)
        controller.applyServerOptions()
        let inv = controller.attachInvocation(name)
        addPane(TerminalPane(title: session.title, tmuxName: name, executable: inv.executable, args: inv.args))
        tmuxSessions = controller.listSessions()
    }

    func openTmux(_ session: TmuxSession) {
        guard let controller else { needsTmuxInstall = true; return }
        if focusExistingPane(named: session.name) { return }
        controller.applyServerOptions()
        let inv = controller.attachInvocation(session.name)
        addPane(TerminalPane(title: session.name, tmuxName: session.name, executable: inv.executable, args: inv.args))
    }

    /// Create a new named Claude session in `cwd`. When `asWorktree` is true the
    /// session runs in a freshly created git worktree under that directory.
    /// Returns nil on success, or an error message to surface in the modal.
    func createNew(name: String, cwd: String, asWorktree: Bool) -> String? {
        guard let controller else { needsTmuxInstall = true; return "tmux is not installed." }

        // Pre-flight: surface a friendly modal error before opening a pane,
        // rather than letting `claude --worktree` fail inside the terminal.
        if asWorktree, GitWorktree.repoRoot(of: cwd) == nil {
            return "Selected directory is not a git repo, so a worktree cannot be created."
        }

        let tmuxName = TmuxController.sanitize(name)
        if focusExistingPane(named: tmuxName) { return nil }
        let finalName = controller.hasSession(tmuxName)
            ? tmuxName
            : controller.prepareNew(name: name, cwd: cwd, asWorktree: asWorktree)
        guard let finalName else { return "Could not create the tmux session." }
        controller.applyServerOptions()
        let inv = controller.attachInvocation(finalName)
        addPane(TerminalPane(title: name, tmuxName: finalName, executable: inv.executable, args: inv.args))
        refresh()
        return nil
    }

    /// If a pane is already attached to the given tmux session, focus it and report true.
    private func focusExistingPane(named tmuxName: String) -> Bool {
        if let existing = panes.first(where: { $0.tmuxName == tmuxName }) {
            focusedPaneID = existing.id
            return true
        }
        return false
    }

    // MARK: - Pane management

    private func addPane(_ pane: TerminalPane) {
        if panes.count < maxPanes {
            panes.append(pane)
        } else if let focused = focusedPaneID, let idx = panes.firstIndex(where: { $0.id == focused }) {
            panes[idx] = pane
        } else {
            panes[panes.count - 1] = pane
        }
        focusedPaneID = pane.id
        sidebarFocused = false
    }

    /// Register a pane's terminal view so focus can be applied imperatively.
    func registerPaneView(_ id: UUID, _ view: NSView) {
        paneViews[id] = WeakViewBox(view)
    }

    func focusPane(_ index: Int) {
        guard panes.indices.contains(index) else { return }
        let id = panes[index].id
        focusedPaneID = id
        sidebarFocused = false
        // Grab first responder directly. Relying on a SwiftUI re-render fails
        // when focusedPaneID is unchanged (e.g. ⌘` → ⌘1 on the same pane), so
        // updateNSView never re-applies focus.
        if let view = paneViews[id]?.view, let window = view.window {
            window.makeFirstResponder(view)
        }
    }

    func closePane(_ id: UUID) {
        panes.removeAll { $0.id == id }
        paneViews[id] = nil
        if focusedPaneID == id { focusedPaneID = panes.last?.id }
    }

    // MARK: - tmux install

    func installTmux() {
        guard !installing else { return }
        installing = true
        installLog = "Installing tmux via Homebrew...\n"
        TmuxDetector.installViaBrew(
            onOutput: { [weak self] chunk in
                Task { @MainActor in self?.installLog += chunk }
            },
            completion: { [weak self] success in
                Task { @MainActor in
                    guard let self else { return }
                    self.installing = false
                    if success {
                        self.tmuxPath = TmuxDetector.resolve()
                        self.needsTmuxInstall = (self.tmuxPath == nil)
                        TmuxConfig.ensureDefaults()
                        self.refresh()
                    } else {
                        self.installLog += "\nInstallation failed."
                    }
                }
            }
        )
    }
}
