import Foundation
import Observation
import SwiftData

@MainActor
@Observable
final class PhrasesViewModel {
    struct Card: Identifiable, Equatable {
        var symbol: String
        var title: String
        var detail: String
        var translation: String
        var id: String { symbol + detail }
    }

    /// What the sheet shows: a card, or an empty conversation.
    enum Sheet: Identifiable, Equatable {
        case card(Card), chat, newCard

        var id: String {
            switch self {
            case let .card(card): card.id
            case .chat: "chat"
            case .newCard: "newCard"
            }
        }
    }

    var sheet: Sheet?

    /// The app's language comes first and the other one below it.
    func card(for phrase: BuiltInPhrase, language: AppLanguage) -> Card {
        let other: AppLanguage = language.isArabic ? .english : .arabic
        let own: AppLanguage = language.isArabic ? .arabic : .english
        return Card(symbol: phrase.symbol, title: own.string(phrase.title), detail: own.string(phrase.detail),
                    translation: other.string(phrase.detail))
    }

    func card(for phrase: Phrase) -> Card {
        Card(symbol: "text.bubble", title: phrase.text, detail: phrase.text, translation: phrase.translation)
    }

    func add(_ text: String, to context: ModelContext) {
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        context.insert(Phrase(text: text))
        try? context.save()
    }

    func delete(_ phrase: Phrase, from context: ModelContext) {
        context.delete(phrase)
        try? context.save()
    }
}

/// Two people take turns typing: the user and the person helping them.
@MainActor
@Observable
final class ChatViewModel {
    private(set) var isChatting: Bool
    private(set) var messages: [ConversationMessage] = []
    var draft = ""
    var isReply = false

    /// Without a card there is nothing to show, so it opens as a conversation.
    init(card: PhrasesViewModel.Card?) {
        isChatting = card == nil
        if let card { messages = [ConversationMessage(text: card.detail, isReply: false)] }
    }

    var canSend: Bool { !draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    /// The card was the user's message, so the other person writes next.
    func beginChat() {
        isReply = true
        isChatting = true
    }

    func send() {
        guard canSend else { return }
        messages.append(ConversationMessage(text: draft.trimmingCharacters(in: .whitespacesAndNewlines), isReply: isReply))
        draft = ""
        isReply.toggle()
    }
}
