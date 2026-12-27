import Foundation

/// One line of a face-to-face conversation typed on this iPhone. Never saved.
struct ConversationMessage: Identifiable, Equatable {
    let id = UUID()
    var text: String
    var isReply: Bool
}
