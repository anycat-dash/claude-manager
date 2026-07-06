import Foundation

struct ClaudeSession: Identifiable, Hashable {
    let id: String          // session UUID (jsonl filename)
    let title: String
    let cwd: String
    let lastActive: Date
    let jsonlPath: URL

    var displayCwd: String {
        (cwd as NSString).abbreviatingWithTildeInPath
    }
}
