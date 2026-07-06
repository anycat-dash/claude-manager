import Foundation

enum ClaudeSessionLoader {
    static let projectsDir = FileManager.default
        .homeDirectoryForCurrentUser
        .appendingPathComponent(".claude/projects")

    /// Scan ~/.claude/projects/*/*.jsonl and return the most recently active sessions.
    static func load(limit: Int = 15) -> [ClaudeSession] {
        let fm = FileManager.default
        guard let projects = try? fm.contentsOfDirectory(
            at: projectsDir,
            includingPropertiesForKeys: nil
        ) else { return [] }

        var sessions: [ClaudeSession] = []
        for project in projects {
            guard let files = try? fm.contentsOfDirectory(
                at: project,
                includingPropertiesForKeys: [.contentModificationDateKey]
            ) else { continue }

            for file in files where file.pathExtension == "jsonl" {
                if let session = parse(file) {
                    sessions.append(session)
                }
            }
        }

        return sessions
            .sorted { $0.lastActive > $1.lastActive }
            .prefix(limit)
            .map { $0 }
    }

    private static func parse(_ url: URL) -> ClaudeSession? {
        guard let content = try? String(contentsOf: url, encoding: .utf8) else { return nil }

        let id = url.deletingPathExtension().lastPathComponent
        var cwd: String?
        var aiTitle: String?
        var lastPrompt: String?
        var firstUser: String?
        var lastTimestamp: Date?

        for line in content.split(separator: "\n", omittingEmptySubsequences: true) {
            guard let data = line.data(using: .utf8),
                  let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
            else { continue }

            if let c = obj["cwd"] as? String { cwd = c }
            if let ts = obj["timestamp"] as? String,
               let date = ISO8601DateFormatter.cached.date(from: ts) {
                lastTimestamp = date
            }

            switch obj["type"] as? String {
            case "ai-title":
                if let t = obj["aiTitle"] as? String, !t.isEmpty { aiTitle = t }
            case "last-prompt":
                if let p = obj["lastPrompt"] as? String, !p.isEmpty { lastPrompt = p }
            case "user":
                if firstUser == nil { firstUser = extractText(obj["message"]) }
            default:
                break
            }
        }

        let mtime = (try? url.resourceValues(forKeys: [.contentModificationDateKey]))?
            .contentModificationDate
        let lastActive = lastTimestamp ?? mtime ?? .distantPast

        let title = aiTitle
            ?? lastPrompt
            ?? firstUser
            ?? id
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)

        return ClaudeSession(
            id: id,
            title: String(trimmed.prefix(80)),
            cwd: cwd ?? FileManager.default.homeDirectoryForCurrentUser.path,
            lastActive: lastActive,
            jsonlPath: url
        )
    }

    private static func extractText(_ message: Any?) -> String? {
        guard let message = message as? [String: Any] else { return nil }
        if let s = message["content"] as? String { return s }
        if let arr = message["content"] as? [[String: Any]] {
            return arr.compactMap { $0["text"] as? String }.first
        }
        return nil
    }
}

private extension ISO8601DateFormatter {
    nonisolated(unsafe) static let cached: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f
    }()
}
