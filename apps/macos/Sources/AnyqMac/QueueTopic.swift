import Foundation

struct QueueTopic: Decodable, Identifiable {
    var id: String { name }
    let name: String
    let capacity: Int
    let autostart: Bool?
    let running: Int
    let queued: Int
}

