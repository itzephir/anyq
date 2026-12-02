import Foundation

struct QueueTask: Decodable, Identifiable {
    var id: UInt64 { sequence }
    let name: String
    let sequence: UInt64
    let state: String
    let topics: [String]
    let autostartDefault: Bool
    let stopped: Bool
}
