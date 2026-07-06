import Foundation

enum GitWorktree {
    /// Resolve an absolute path to git, or nil if not found.
    static func gitPath() -> String? {
        for path in ["/usr/bin/git", "/opt/homebrew/bin/git", "/usr/local/bin/git"]
        where FileManager.default.isExecutableFile(atPath: path) {
            return path
        }
        return nil
    }

    /// The repo root containing `dir`, or nil if `dir` is not inside a git repo.
    static func repoRoot(of dir: String) -> String? {
        guard let git = gitPath() else { return nil }
        let (status, out) = run(git, ["-C", dir, "rev-parse", "--show-toplevel"])
        guard status == 0 else { return nil }
        let root = out.trimmingCharacters(in: .whitespacesAndNewlines)
        return root.isEmpty ? nil : root
    }

    private static func run(_ executable: String, _ args: [String]) -> (Int32, String) {
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: executable)
        proc.arguments = args
        let pipe = Pipe()
        proc.standardOutput = pipe
        proc.standardError = pipe
        do {
            try proc.run()
            proc.waitUntilExit()
        } catch {
            return (-1, error.localizedDescription)
        }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        return (proc.terminationStatus, String(data: data, encoding: .utf8) ?? "")
    }
}
