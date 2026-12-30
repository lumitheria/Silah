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

    // Original spellings from the supplied name datasets, for presentation only.
    private static let displaySpellings: [String: [String]] = {
        guard let url = Bundle.main.url(
            forResource: "sila_display_spellings", withExtension: "json"
        ),
        let data = try? Data(contentsOf: url),
        let spellings = try? JSONDecoder().decode([String: [String]].self, from: data)
        else { return [:] }
        return spellings
    }()

    // Convert the display of the complete name, without modifying the
    // listening target, stored name, or matching rules.
    static func displayName(_ original: String, arabic: Bool, isNumber: Bool) -> String {
        guard !isNumber else { return original }
        let clean = original.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return original }
        let words = clean.split(whereSeparator: \.isWhitespace).map(String.init)

        // Convert whole known compound names before trying each word.
        var pieces: [String] = []
        var index = 0
        while index < words.count {
            let word = words[index]
            if containsArabic(word) == arabic {
                pieces.append(word)
                index += 1
                continue
            }

            var replacement: String?
            var consumed = 1
            for length in stride(from: min(3, words.count - index), through: 1, by: -1) {
                let span = words[index..<(index + length)]
                guard span.allSatisfy({ containsArabic($0) != arabic }) else { continue }
                if let known = cardSpelling(span.joined(separator: " "), arabic: arabic) {
                    replacement = known
                    consumed = length
                    break
                }
            }

            // An unseen Arabic word can be transliterated approximately.
            // Unresolved English words retain their original spelling.
            if replacement == nil && !arabic,
               let latin = word.applyingTransform(.toLatin, reverse: false),
               !containsArabic(latin) {
                replacement = titleFirst(latin.folding(options: .diacriticInsensitive, locale: nil))
            }

            pieces.append(replacement ?? word)
            index += consumed
        }

        let converted = pieces.joined(separator: " ")
        // The full registered name is never lost or guessed away.
        return converted == clean ? original : "\(converted) (\(original))"
    }

    private static func cardSpelling(_ name: String, arabic: Bool) -> String? {
        if !arabic { return knownDisplayName(name, wantsArabic: false) }

        var key = latinKey(name)
        // Allow exact dictionary aliases written with a joined Al/El prefix.
        // This affects display only, not recognition.
        if reverseIndex[key] == nil, !key.contains(" "),
           key.count > 2, key.hasPrefix("al") || key.hasPrefix("el") {
            let spaced = String(key.prefix(2)) + " " + String(key.dropFirst(2))
            if reverseIndex[spaced] != nil { key = spaced }
        }
        let candidates = reverseIndex[key] ?? []
        if candidates.count == 1, let candidate = candidates.first {
            return canonicalSpelling(candidate) ?? candidate
        }

        // Prefer actual spellings from our supplied source names.
        // Only consider matches in the first two aliases; no fuzzy matching.
        // The rank is a suggestion, not proof of identity.
        var ranked: [(name: String, canonical: Bool, count: Int, index: Int)] = []
        for candidate in candidates {
            guard let aliases = dictionary[candidate],
                  let position = aliases.firstIndex(where: { latinKey($0) == key }),
                  position < 2 else { continue }
            let canonical = canonicalSpelling(candidate)
            ranked.append((canonical ?? candidate, canonical != nil, aliases.count, position))
        }
        ranked.sort {
            if $0.canonical != $1.canonical { return $0.canonical && !$1.canonical }
            if $0.count != $1.count { return $0.count > $1.count }
            if $0.index != $1.index { return $0.index < $1.index }
            return $0.name < $1.name
        }
        guard let best = ranked.first else { return nil }
        if ranked.count > 1,
           ranked[1].canonical == best.canonical,
           ranked[1].count == best.count,
           ranked[1].index == best.index { return nil }
        return best.name
    }

    private static func canonicalSpelling(_ key: String) -> String? {
        guard let spellings = displaySpellings[key], spellings.count == 1 else { return nil }
        return spellings.first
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
