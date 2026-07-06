import Foundation

struct TmuxController {
    let tmuxPath: String

    // MARK: - Listing

    func listSessions() -> [TmuxSession] {
        let fmt = "#{session_name}\t#{session_windows}\t#{session_attached}\t#{session_created}"
        guard let out = run(["list-sessions", "-F", fmt]) else { return [] }
        return out
            .split(separator: "\n")
            .compactMap { line in
                let parts = line.components(separatedBy: "\t")
                guard parts.count == 4 else { return nil }
                let created = Double(parts[3]).map { Date(timeIntervalSince1970: $0) } ?? Date()
                return TmuxSession(
                    name: parts[0],
                    windows: Int(parts[1]) ?? 1,
                    attached: (Int(parts[2]) ?? 0) > 0,
                    created: created
                )
            }
    }

    func hasSession(_ name: String) -> Bool {
        runStatus(["has-session", "-t", name]) == 0
    }

    /// Apply global options to the running server so they take effect without restarting sessions.
    func applyServerOptions() {
        _ = run(["set-option", "-g", "mouse", "on"])
        _ = run(["set-option", "-g", "history-limit", "10000"])
    }

    // MARK: - Creating sessions

    /// Deterministic tmux session name for a Claude session.
    func resumeName(for session: ClaudeSession) -> String {
        Self.sanitize("cm-\(session.id.prefix(8))")
    }

    /// Ensure a detached tmux session exists that is resuming the given Claude session.
    /// Returns the tmux session name to attach to.
    func prepareResume(_ session: ClaudeSession) -> String {
        let name = resumeName(for: session)
        if !hasSession(name) {
            _ = run(["new-session", "-d", "-s", name, "-c", session.cwd])
            sendCommand(to: name, command: "claude --resume \(shellQuote(session.id))")
        }
        return name
    }

    /// Create a detached tmux session named `name` running a fresh, named Claude session.
    /// When `asWorktree` is true, Claude itself creates a git worktree for the session
    /// (`claude --worktree <name>`) in the repo at `cwd`.
    /// Returns the tmux session name, or nil if the name already exists.
    func prepareNew(name rawName: String, cwd: String, asWorktree: Bool = false) -> String? {
        let name = Self.sanitize(rawName)
        guard !name.isEmpty, !hasSession(name) else { return nil }
        _ = run(["new-session", "-d", "-s", name, "-c", cwd])
        let quoted = shellQuote(rawName)
        let command = asWorktree
            ? "claude -n \(quoted) --worktree \(quoted)"
            : "claude -n \(quoted)"
        sendCommand(to: name, command: command)
        return name
    }

    /// Kill a tmux session by name. Returns true on success.
    @discardableResult
    func killSession(_ name: String) -> Bool {
        runStatus(["kill-session", "-t", name]) == 0
    }

    private func sendCommand(to session: String, command: String) {
        _ = run(["send-keys", "-t", session, command, "Enter"])
    }

    // MARK: - Attach command (for SwiftTerm panes)

    /// Args to spawn in a terminal pane to attach to a tmux session.
    func attachInvocation(_ name: String) -> (executable: String, args: [String]) {
        (tmuxPath, ["attach-session", "-t", name])
    }

    // MARK: - Helpers

    @discardableResult
    private func run(_ args: [String]) -> String? {
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: tmuxPath)
        proc.arguments = args
        let pipe = Pipe()
        proc.standardOutput = pipe
        proc.standardError = Pipe()
        do {
            try proc.run()
            proc.waitUntilExit()
        } catch {
            return nil
        }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        return String(data: data, encoding: .utf8)
    }

    private func runStatus(_ args: [String]) -> Int32 {
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: tmuxPath)
        proc.arguments = args
        proc.standardOutput = Pipe()
        proc.standardError = Pipe()
        do {
            try proc.run()
            proc.waitUntilExit()
        } catch {
            return -1
        }
        return proc.terminationStatus
    }

    static func sanitize(_ name: String) -> String {
        // tmux session names cannot contain '.' or ':'; trim whitespace.
        let cleaned = name
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: ".", with: "_")
            .replacingOccurrences(of: ":", with: "_")
            .replacingOccurrences(of: " ", with: "-")
        return String(cleaned.prefix(60))
    }

    private func shellQuote(_ s: String) -> String {
        "'" + s.replacingOccurrences(of: "'", with: "'\\''") + "'"
    }
}
