import Foundation

/// Distinguishes the all-topics row from a canonical topic with an empty name.
enum TopicSelection: Hashable {
    case all
    case topic(Data)
}
