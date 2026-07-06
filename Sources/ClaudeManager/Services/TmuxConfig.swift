import Foundation

enum TmuxConfig {
    static let path = FileManager.default
        .homeDirectoryForCurrentUser
        .appendingPathComponent(".tmux.conf")

    static let desiredLines = [
        "set -g mouse on",
        "set -g history-limit 10000"
    ]

    /// Append the desired settings to ~/.tmux.conf if they aren't already present.
    /// Idempotent: existing matching lines are left untouched and never duplicated.
    static func ensureDefaults() {
        let existing = (try? String(contentsOf: path, encoding: .utf8)) ?? ""
        let existingLines = Set(
            existing
                .split(separator: "\n", omittingEmptySubsequences: false)
                .map { $0.trimmingCharacters(in: .whitespaces) }
        )

        let missing = desiredLines.filter { !existingLines.contains($0) }
        guard !missing.isEmpty else { return }

        var output = existing
        if !output.isEmpty && !output.hasSuffix("\n") {
            output += "\n"
        }
        output += "\n# Added by Claude Manager\n"
        output += missing.joined(separator: "\n")
        output += "\n"

        try? output.write(to: path, atomically: true, encoding: .utf8)
    }
}
