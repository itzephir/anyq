import Foundation

struct QueueTopic: Decodable, Identifiable {
    // Swift String equality normalizes Unicode; queue identities preserve UTF-8 bytes.
    var id: Data { Data(name.utf8) }
    let name: String
    let capacity: Int
    let autostart: Bool?
    let running: Int
    let queued: Int
}

