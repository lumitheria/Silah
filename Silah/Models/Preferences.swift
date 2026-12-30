import SwiftUI

enum AlertStyle: String, CaseIterable, Identifiable {
    case long, short, flash

    var id: Self { self }

    var title: LocalizedStringKey {
        switch self {
        case .long: "Long"
        case .short: "Short"
        case .flash: "Flash"
        }
    }

    var explanation: LocalizedStringKey {
        switch self {
        case .long: "Long: strong vibration that repeats for 25 seconds."
        case .short: "Short: a few quick vibrations."
        case .flash: "Flash: the light on the back of the iPhone blinks."
        }
    }

    /// How Sara's SilaCallNotifier stores the same choice.
    var notifierMode: String {
        switch self {
        case .long: "طويل"
        case .short: "قصير"
        case .flash: "فلاش"
        }
    }

    var symbol: String {
        switch self {
        case .long: "bell.and.waves.left.and.right.fill"
        case .short: "bell.fill"
        case .flash: "flashlight.on.fill"
        }
    }
}

/// `system` follows the iPhone until the user picks dark or light.
enum AppAppearance: String, Identifiable {
    case dark, light, system

    static let choices = [dark, light]

    var id: Self { self }

    var title: LocalizedStringKey { self == .light ? "Light" : "Dark" }
}

/// The app follows the iPhone's language until the user picks one.
enum AppLanguage: String, Identifiable {
    case system, arabic, english

    static let choices = [arabic, english]

    var id: Self { self }

    /// Each language is written in its own script, so anyone can find theirs.
    var label: Text { Text(verbatim: isArabic ? "العربية" : "English") }

    var isArabic: Bool {
        switch self {
        case .system: Bundle.main.preferredLocalizations.first?.hasPrefix("ar") ?? false
        case .arabic: true
        case .english: false
        }
    }

    var locale: Locale {
        self == .system ? .current : Locale(identifier: isArabic ? "ar" : "en")
    }

    /// For text outside SwiftUI views, such as notifications and speech.
    func string(_ resource: LocalizedStringResource) -> String {
        var resource = resource
        resource.locale = locale
        return String(localized: resource)
    }
}

/// What the app listens for.
enum WaitTarget: Equatable {
    case name(String)
    case number(String)

    var label: String {
        switch self {
        case let .name(text), let .number(text): text
        }
    }

    var waitType: WaitType {
        if case .name = self { .name } else { .number }
    }

    /// What is matched against the speech. Sara's dictionary knows first names, and a call may skip or
    /// add family names, so only the first name is used. A ticket such as "A58" is called by its digits.
    var spokenText: String {
        switch self {
        case let .name(text): Self.firstName(text)
        case let .number(text): String(text.filter(\.isWholeNumber))
        }
    }

    private static func firstName(_ text: String) -> String {
        let words = text.split(whereSeparator: \.isWhitespace).map(String.init)
        guard let first = words.first else { return "" }
        // "عبد الله" and "أم محمد" are one name in two words.
        let needsNext = ["عبد", "ابو", "أبو", "ام", "أم"].contains(first) || first.count < 2
        return needsNext ? words.prefix(2).joined(separator: " ") : first
    }

    /// Require a first name, father's name and family name in name mode.
    /// The first name may itself contain two words (for example, عبد الله).
    static func isFullName(_ text: String) -> Bool {
        let words = text.split(whereSeparator: \.isWhitespace)
        let givenName = firstName(text)
        let givenWordCount = givenName.split(whereSeparator: \.isWhitespace).count
        return givenWordCount > 0
            && words.count >= givenWordCount + 2
            && NameText.tokens(givenName).joined().count >= 2
            && words.allSatisfy { word in
                word.unicodeScalars.contains { CharacterSet.letters.contains($0) }
            }
    }

    /// False when there is too little to listen for.
    var isValid: Bool {
        switch self {
        case let .name(text): Self.isFullName(text)
        case .number: !spokenText.isEmpty
        }
    }
}
