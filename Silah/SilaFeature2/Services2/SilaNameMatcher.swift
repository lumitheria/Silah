import Foundation

enum SilaNameMatcher {
    // MARK: - Load existing JSON
    private static let dictionary: [String: [String]] = {
        guard let url = Bundle.main.url(
            forResource: "sila_name_aliases",
            withExtension: "json"
        ) else {
            print("Name dictionary not found in app bundle")
            return [:]
        }
        do {
            let data = try Data(contentsOf: url)
            let names = try JSONDecoder().decode([String: [String]].self, from: data)
            print("Name dictionary loaded:", names.count)
            return names
        } catch {
            print("Name dictionary error:", error)
            return [:]
        }
    }()

    // Build lazily, once, only when an English name is entered.
    // Keep exact Latin spelling (case-insensitive) first, to limit collisions.
    private static let reverseIndex: [String: Set<String>] = {
        var index: [String: Set<String>] = [:]
        for (arabic, variants) in dictionary {
            for variant in variants {
                let key = latinKey(variant)
                guard !key.isEmpty else { continue }
                index[key, default: []].insert(arabic)
            }
        }
        print("Name reverse index ready:", index.count)
        return index
    }()

    // MARK: - Bidirectional lookup
    static func aliases(for name: String) -> [String] {
        let clean = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return [] }

        if containsArabic(clean) {
            let key = normalizeArabic(clean)
            if let variants = dictionary[key], !variants.isEmpty {
                print("Name aliases source: Arabic JSON")
                return variants
            }
            // Preserve the previous Arabic-to-Latin fallback for unseen names.
            let latin = clean.applyingTransform(.toLatin, reverse: false) ?? clean
            return [latin.folding(options: .diacriticInsensitive, locale: nil)]
        }

        let key = latinKey(clean)
        guard !key.isEmpty else { return [] }

        if let arabicNames = reverseIndex[key], !arabicNames.isEmpty {
            print("Name aliases source: reverse JSON; candidates:", arabicNames.count)
            // Do not expand every other Latin spelling from ambiguous matches.
            // One English spelling can refer to more than one Arabic name.
            return Array(arabicNames).sorted()
        }

        // Relax accents only when an exact spelling has no result.
        let folded = latinKey(clean, ignoreAccents: true)
        var candidates = Set<String>()
        for (variant, arabicNames) in reverseIndex {
            if latinKey(variant, ignoreAccents: true) == folded {
                candidates.formUnion(arabicNames)
            }
        }
        print("Name aliases source: reverse accent fallback; candidates:", candidates.count)
        return candidates.sorted()
    }

    // Presentation only. Keep the raw recognition transcript unchanged.
    // Convert names to the script of the registered name, not their meanings.
    static func displayContinuation(_ text: String, matchingInput input: String) -> String {
        let wantsArabic = containsArabic(input)
        guard let regex = try? NSRegularExpression(pattern: "[\\p{L}\\p{M}]+(?:[-'’][\\p{L}\\p{M}]+)*") else {
            return text
        }
        let wordRanges = regex.matches(in: text, range: NSRange(text.startIndex..., in: text))
            .compactMap { Range($0.range, in: text) }
        guard !wordRanges.isEmpty else { return text }

        var output = ""
        var cursor = text.startIndex
        var index = 0
        while index < wordRanges.count {
            let range = wordRanges[index]
            output += String(text[cursor..<range.lowerBound])
            let word = String(text[range])
            if containsArabic(word) == wantsArabic {
                output += word
                cursor = range.upperBound
                index += 1
                continue
            }

            // Prefer a known compound name over separate tokens.
            var replacement: String?
            var consumed = 1
            let maxWords = min(3, wordRanges.count - index)
            for length in stride(from: maxWords, through: 1, by: -1) {
                let last = index + length - 1
                let span = range.lowerBound..<wordRanges[last].upperBound
                let candidate = String(text[span])
                // Do not combine across punctuation or across languages.
                let sameScript = (index...last).allSatisfy {
                    containsArabic(String(text[wordRanges[$0]])) != wantsArabic
                }
                let whitespaceOnly = (index..<last).allSatisfy {
                    text[wordRanges[$0].upperBound..<wordRanges[$0 + 1].lowerBound]
                        .allSatisfy { $0.isWhitespace }
                }
                guard sameScript && whitespaceOnly else { continue }
                if let converted = knownDisplayName(candidate, wantsArabic: wantsArabic) {
                    replacement = converted
                    consumed = length
                    break
                }
            }

            if replacement == nil && !wantsArabic {
                // Unseen Arabic names: ICU transliteration is approximate.
                if let latin = word.applyingTransform(.toLatin, reverse: false),
                   !containsArabic(latin) {
                    replacement = titleFirst(latin.folding(options: .diacriticInsensitive, locale: nil))
                }
            }
            // For unknown or ambiguous Latin-to-Arabic names retain the actual
            // spelling instead of silently choosing a different person's name.
            output += replacement ?? word
            cursor = wordRanges[index + consumed - 1].upperBound
            index += consumed
        }
        output += String(text[cursor...])
        return output
    }

    private static func knownDisplayName(_ name: String, wantsArabic: Bool) -> String? {
        if wantsArabic {
            let candidates = reverseIndex[latinKey(name)] ?? []
            // Do not select an arbitrary Arabic spelling when it is ambiguous.
            return candidates.count == 1 ? candidates.first : nil
        }
        let normalized = normalizeArabic(name)
        guard let variants = dictionary[normalized], let first = variants.first else { return nil }
        // Keep a surname's Arabic definite article when the data includes it.
        let preferred = normalized.hasPrefix("ال")
            ? (variants.first { latinKey($0).hasPrefix("al ") } ?? first)
            : first
        return titleFirst(preferred)
    }

    private static func titleFirst(_ value: String) -> String {
        guard let first = value.first else { return value }
        return String(first).uppercased() + String(value.dropFirst())
    }

    private static func containsArabic(_ value: String) -> Bool {
        value.unicodeScalars.contains { scalar in
            CharacterSet.letters.contains(scalar) && (
                (0x0600...0x06FF).contains(scalar.value) ||
                (0x0750...0x077F).contains(scalar.value) ||
                (0x08A0...0x08FF).contains(scalar.value)
            )
        }
    }

    private static func latinKey(_ value: String, ignoreAccents: Bool = false) -> String {
        let options: String.CompareOptions = ignoreAccents
            ? [.caseInsensitive, .diacriticInsensitive]
            : [.caseInsensitive]
        return value.precomposedStringWithCompatibilityMapping
            .folding(options: options, locale: Locale(identifier: "en_US_POSIX"))
            .lowercased()
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { !$0.isEmpty }
            .joined(separator: " ")
    }

    private static func normalizeArabic(_ name: String) -> String {
        var cleaned = ""
        for scalar in name.precomposedStringWithCompatibilityMapping.unicodeScalars {
            switch scalar.value {
            case 0x0640, 0x064B...0x065F, 0x0670:
                continue
            default:
                cleaned.unicodeScalars.append(scalar)
            }
        }
        return cleaned
            .replacingOccurrences(of: "أ", with: "ا")
            .replacingOccurrences(of: "إ", with: "ا")
            .replacingOccurrences(of: "آ", with: "ا")
            .replacingOccurrences(of: "ة", with: "ه")
            .split(whereSeparator: { $0.isWhitespace })
            .map { word in
                word.hasSuffix("ى") ? String(word.dropLast()) + "ا" : String(word)
            }
            .joined(separator: " ")
    }
}
