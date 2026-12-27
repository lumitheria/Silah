import Foundation
import Observation
import SwiftData

/// The "What are you waiting for?" form.
@MainActor
@Observable
final class ReadyViewModel {
    var isSettingUp = false
    var waitType = WaitType.name
    var number = ""
    var typedName = ""
    var isEditingName = false
    var editedName = ""
    private var nameBeingEdited = ""

    /// Opens with the name chosen and the user's own name filled in. They can still switch to a number.
    func open(ownName: String) {
        waitType = .name
        if typedName.isEmpty { typedName = ownName }
        isSettingUp = true
    }

    /// The user's own name first, then the names used before, without repeats.
    func names(own: String, saved: [String]) -> [String] {
        var seen = Set<[String]>()
        return ([own] + saved).filter { name in
            let tokens = NameText.tokens(name)
            return !tokens.isEmpty && seen.insert(tokens).inserted
        }
    }

    /// Names used before that fit what is typed so far. All of them while the field is empty.
    func suggestions(from names: [String]) -> [String] {
        let typed = NameText.tokens(typedName).joined(separator: " ")
        guard !typed.isEmpty else { return names }
        return names.filter {
            let name = NameText.tokens($0).joined(separator: " ")
            return name != typed && name.hasPrefix(typed)
        }
    }

    var target: WaitTarget? {
        let target: WaitTarget
        switch waitType {
        case .number:
            target = .number(number.trimmingCharacters(in: .whitespacesAndNewlines))
        case .name:
            target = .name(typedName.trimmingCharacters(in: .whitespacesAndNewlines))
        }
        return target.isValid ? target : nil
    }

    /// The typed name when it isn't in the list yet, so it can be saved for next time.
    func newName(from target: WaitTarget, names: [String]) -> String? {
        guard case let .name(name) = target else { return nil }
        let tokens = NameText.tokens(name)
        return names.contains { NameText.tokens($0) == tokens } ? nil : name
    }

    func remember(_ target: WaitTarget, names: [String], in context: ModelContext) {
        guard let name = newName(from: target, names: names) else { return }
        context.insert(SavedName(text: name))
        try? context.save()
    }

    // MARK: Editing the names used before

    /// Deletes every copy of the name, including the user's own name in Settings.
    /// Otherwise another copy, such as ساره for سارة, would take its place in the list.
    func delete(_ name: String, saved: [SavedName], settings: AppSettings, in context: ModelContext) {
        copies(of: name, in: saved).forEach { context.delete($0) }
        if isSame(settings.name, name) { settings.name = "" }
        try? context.save()
    }

    func beginEditing(_ name: String) {
        nameBeingEdited = name
        editedName = name
        isEditingName = true
    }

    func finishEditing(saved: [SavedName], settings: AppSettings, in context: ModelContext) {
        let newName = editedName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !NameText.tokens(newName).isEmpty else { return }
        copies(of: nameBeingEdited, in: saved).forEach { $0.text = newName }
        if isSame(settings.name, nameBeingEdited) { settings.name = newName }
        try? context.save()
        typedName = newName
    }

    private func copies(of name: String, in saved: [SavedName]) -> [SavedName] {
        saved.filter { isSame($0.text, name) }
    }

    private func isSame(_ first: String, _ second: String) -> Bool {
        NameText.tokens(first) == NameText.tokens(second)
    }
}
