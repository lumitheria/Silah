import Foundation
import SwiftData

/// A communication card the user wrote. Synced with CloudKit.
@Model
final class Phrase {
    var text: String = ""
    /// The same sentence in another language. Older versions of the app let the user add one.
    var translation: String = ""
    var createdAt: Date = Date.now

    init(text: String, translation: String = "") {
        self.text = text
        self.translation = translation
    }
}

/// Cards that come with the app. `title` is on the card and `detail` is what the other person reads.
struct BuiltInPhrase: Identifiable {
    var symbol: String
    var title: LocalizedStringResource
    var detail: LocalizedStringResource

    var id: String { symbol }

    init(symbol: String, title: LocalizedStringResource, detail: LocalizedStringResource? = nil) {
        self.symbol = symbol
        self.title = title
        self.detail = detail ?? title
    }

    static let all: [BuiltInPhrase] = [
        BuiltInPhrase(symbol: "hand.raised", title: "I am deaf. Thank you for understanding."),
        BuiltInPhrase(symbol: "timer", title: "Tell me when it's my turn",
                      detail: "Please let me know when it's my turn."),
        BuiltInPhrase(symbol: "figure.stand.dress.line.vertical.figure", title: "Where is the bathroom?"),
        BuiltInPhrase(symbol: "plus", title: "I need help."),
        BuiltInPhrase(symbol: "arrow.left.and.right.circle", title: "Could you make some space?"),
        BuiltInPhrase(symbol: "heart", title: "Thank you.")
    ]
}
