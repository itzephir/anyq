import Foundation

struct PanelState: Decodable {
    let revision: UInt64
    let generation: UInt64
    let status: String
    let path: String
    let source: String
    let errorKind: String
    let lastSuccess: UInt64?
    let preferences: PanelPreferences
    let snapshot: QueueSnapshot?
}

