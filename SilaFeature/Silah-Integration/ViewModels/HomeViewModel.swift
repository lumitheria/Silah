import Foundation
import Observation

/// العقل حق الشاشة الرئيسية: كل المنطق هنا، والشاشة بس تعرض
@Observable
final class HomeViewModel {
    // MARK: حالة الشاشة
    var waitType: WaitType = .name
    var nameInput: String = ""
    var numberInput: String = ""          // رقم الدور ما ينحفظ: يتغير كل مرة
    private(set) var savedNames: [String] = []
    var goToListening = false             // لما يصير true ننتقل لشاشة الاستماع

    private let storage = NameStorage()
    private var lastPrimary = ""

    init() {
        savedNames = storage.load()
        lastPrimary = storage.primaryName
        nameInput = lastPrimary.isEmpty ? (savedNames.first ?? "") : lastPrimary
    }

    // MARK: قراءات
    /// اللي بيسمعه التطبيق: الاسم أو الرقم
    var target: String {
        switch waitType {
        case .name:   return nameInput.trimmingCharacters(in: .whitespacesAndNewlines)
        case .number: return numberInput.trimmingCharacters(in: .whitespacesAndNewlines)
        }
    }

    var canStart: Bool {
        if waitType == .name { return !target.isEmpty }
        return (1...6).contains(target.count)
            && target.allSatisfy { char in
                char.wholeNumberValue != nil
                    && char.unicodeScalars.allSatisfy { CharacterSet.decimalDigits.contains($0) }
            }
    }

    func refreshNames() {
        savedNames = storage.load()
        let current = storage.primaryName
        if current != lastPrimary {
            lastPrimary = current
            nameInput = current
        }
    }

    /// أول اسم محفوظ يطلع كزر سريع (مثل "سارة" في التصميم)
    var quickName: String? { savedNames.first }

    // MARK: أفعال
    func select(_ name: String) {
        nameInput = name
    }

    func delete(_ name: String) {
        savedNames = storage.remove(name)
        if nameInput == name { nameInput = "" }
    }

    func start() {
        guard canStart else { return }
        if waitType == .name {
            savedNames = storage.add(target)   // نحفظ الاسم بس، الرقم لا
        }
        goToListening = true
    }
}
