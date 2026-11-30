import Foundation

struct QueueSnapshot: Decodable {
    let topics: [QueueTopic]
    let tasks: [QueueTask]
    let running: Int
    let queued: Int
}

