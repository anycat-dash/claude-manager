import Foundation

struct TmuxSession: Identifiable, Hashable {
    var id: String { name }
    let name: String
    let windows: Int
    let attached: Bool
    let created: Date
}
