import Foundation
import SwiftData

/// A name the user waited with before, such as their own or a child's.
@Model
final class SavedName {
    var text: String = ""
    var createdAt: Date = Date.now

    init(text: String) {
        self.text = text
    }
}
