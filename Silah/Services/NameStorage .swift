import Foundation

/// المكان الوحيد اللي يحفظ ويقرأ الأسماء — ولا شي غير الأسماء
struct NameStorage {
    private let key = "sila.savedNames"
    private let primaryKey = "saved_name_ar_only"
    private let maxCount = 5                 // نحفظ آخر ٥ أسماء بس
    private let defaults = UserDefaults.standard

    var primaryName: String {
        let saved = defaults.string(forKey: primaryKey)
            ?? defaults.string(forKey: "savedName") ?? ""
        return saved.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    func setPrimaryName(_ name: String) {
        let clean = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return }
        defaults.set(clean, forKey: primaryKey)
        add(clean)
    }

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
        // Removing a recent-name chip does not erase the registered name.
        return names
    }
}
