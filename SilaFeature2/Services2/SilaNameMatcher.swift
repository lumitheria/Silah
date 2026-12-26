import Foundation

enum SilaNameMatcher {

    // MARK: - Load JSON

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

            let names = try JSONDecoder().decode(
                [String: [String]].self,
                from: data
            )

            print("Name dictionary loaded:", names.count)

            return names

        } catch {

            print("Name dictionary error:", error)

            return [:]
        }
    }()

    // MARK: - Get Name Aliases

    static func aliases(for name: String) -> [String] {

        let key = normalize(name)

        if let aliases = dictionary[key], !aliases.isEmpty {

            print("Name aliases source: JSON")

            return aliases
        }

        // Fallback for unseen names

        let latin = name.applyingTransform(
            .toLatin,
            reverse: false
        ) ?? name

        print("Name aliases source: fallback")

        return [
            latin.folding(
                options: .diacriticInsensitive,
                locale: nil
            )
        ]
    }

    // MARK: - Name Normalization

    private static func normalize(_ name: String) -> String {

        var cleaned = ""

        for scalar in name
            .precomposedStringWithCompatibilityMapping
            .unicodeScalars {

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
            .joined(separator: " ")
    }
}
