import Foundation

/// Compares names while ignoring spelling differences that don't matter, such as أ and ا or ة and ه.
enum NameText {
    static func tokens(_ text: String) -> [String] {
        text.lowercased()
            .folding(options: .diacriticInsensitive, locale: nil)
            .map { letter -> String in
                switch letter {
                case "أ", "إ", "آ", "ٱ": "ا"
                case "ى": "ي"
                case "ة": "ه"
                case "ـ": ""
                default: String(letter)
                }
            }
            .joined()
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { !$0.isEmpty }
    }
}
