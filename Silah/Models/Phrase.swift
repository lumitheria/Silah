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
        BuiltInPhrase(symbol: "ear.trianglebadge.exclamationmark", title: "I'm deaf. Please write to me."),
        BuiltInPhrase(symbol: "figure.dress.line.vertical.figure", title: "Where is the bathroom?"),
        BuiltInPhrase(symbol: "mappin.and.ellipse", title: "Where is the place?"),
        BuiltInPhrase(symbol: "moon.stars", title: "Where is the prayer room?"),
        BuiltInPhrase(symbol: "clock.badge.questionmark", title: "How long until my turn?"),
        BuiltInPhrase(symbol: "exclamationmark.bubble", title: "I need help.")
    
    ]
}
