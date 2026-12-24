import Foundation

/// المكان الوحيد اللي يحفظ ويقرأ الأسماء — ولا شي غير الأسماء
struct NameStorage {
    private let key = "sila.savedNames"
    private let maxCount = 5                 // نحفظ آخر ٥ أسماء بس
    private let defaults = UserDefaults.standard

    func load() -> [String] {
        defaults.stringArray(forKey: key) ?? []
    }

    /// يضيف الاسم أول القائمة، بدون تكرار، ويحفظ
    @discardableResult
    func add(_ name: String) -> [String] {
        let clean = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return load() }

        var names = load().filter { $0 != clean }
        names.insert(clean, at: 0)
        names = Array(names.prefix(maxCount))
        defaults.set(names, forKey: key)
        return names
    }

    @discardableResult
    func remove(_ name: String) -> [String] {
        let names = load().filter { $0 != name }
        defaults.set(names, forKey: key)
        return names
    }
}
