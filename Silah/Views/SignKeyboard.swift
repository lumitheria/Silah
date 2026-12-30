import Foundation
import SwiftUI
import UIKit

/// Arabic fingerspelling only. It does not translate Arabic grammar into sign language.
/// Add verified Saudi sign alphabet image sets named sign_0627, sign_0628, etc.
enum SignAlphabet {
    static let letters = Array("ابتثجحخدذرزسشصضطظعغفقكلمنهوي")
    static let extraLetters = Array("أإآءؤئةى")
    static let numbers = Array("٠١٢٣٤٥٦٧٨٩")
    static let supported = Set(letters + extraLetters + numbers)
    
    static func characters(in text: String) -> [Character] {
        let clean = text.precomposedStringWithCanonicalMapping.unicodeScalars.filter {
            // Ignore Arabic vowel marks and tatweel in the display, not in the message.
            !(0x064B...0x0652).contains($0.value) && $0.value != 0x0640 && $0.value != 0x0670
        }
        return Array(String(String.UnicodeScalarView(clean)))
    }

    static func hasArabicLetters(in text: String) -> Bool {
        characters(in: text).contains { letters.contains($0) || extraLetters.contains($0) }
    }

    static func imageName(for character: Character) -> String? {
        guard supported.contains(character), character.unicodeScalars.count == 1,
              let scalar = character.unicodeScalars.first else { return nil }
        return String(format: "sign_%04X", scalar.value)
    }

    static func image(for character: Character) -> UIImage? {
        guard let name = imageName(for: character) else { return nil }
        return UIImage(named: name)
    }
}

private struct SignLetterTile: View {
    let letter: Character
    let imageHeight: CGFloat

    var body: some View {
        VStack(spacing: 3) {
            if let image = SignAlphabet.image(for: letter) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .frame(height: imageHeight)
                    .accessibilityHidden(true)
                Text(verbatim: String(letter))
                    .font(.caption.weight(.medium))
            } else {
                // A missing graphic is a text-only key, never a fabricated hand sign.
                Text(verbatim: String(letter))
                    .font(.title3.weight(.semibold))
                    .frame(minHeight: imageHeight)
            }
        }
        .foregroundStyle(Theme.text)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 5)
        .accessibilityLabel(Text(verbatim: String(letter)))
    }
}

/// The familiar Arabic-keyboard label above its corresponding sign image(s).
private struct SignKeyboardKey: View {
    let title: String

    private var images: [UIImage] {
        title.compactMap { SignAlphabet.image(for: $0) }
    }

    var body: some View {
        let signImages = images
        VStack(spacing: 4) {
            if !signImages.isEmpty && signImages.count == title.count {
                Text(verbatim: title)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Theme.onSoftFill)
                // "لا" is typed as two letters, so it shows ل then ا.
                // It is not treated as a newly invented single hand sign.
                HStack(spacing: 1) {
                    ForEach(Array(signImages.enumerated()), id: \.offset) { item in
                        Image(uiImage: item.element)
                            .resizable()
                            .scaledToFit()
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                }
                .environment(\.layoutDirection, .rightToLeft)
                .frame(height: 34)
                .padding(.horizontal, 2)
                .accessibilityHidden(true)
            } else {
                // Keep the key usable until its verified image is available.
                Text(verbatim: title)
                    .font(.system(size: 23, weight: .semibold))
                    .foregroundStyle(Theme.text)
            }
        }
        .padding(.vertical, 6)
        .frame(maxWidth: .infinity)
        .frame(height: 67)
        .background(Theme.softFill, in: RoundedRectangle(cornerRadius: 11))
        .overlay {
            RoundedRectangle(cornerRadius: 11)
                .strokeBorder(Theme.brand.opacity(0.18), lineWidth: 1)
        }
        .contentShape(Rectangle())
    }
}

/// In-app keyboard: appends text directly to the existing conversation draft.
struct SignKeyboard: View {
    @Binding var text: String
    @Environment(AppSettings.self) private var settings
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var showsExtras = false

    // Explicit physical left-to-right rows, the familiar Arabic keyboard layout.
    // This keeps each letter in the same position in either app language.
    private let letterRows: [[String]] = [
        ["ض", "ص", "ث", "ق", "ف", "غ", "ع", "ه", "خ", "ح", "ج"],
        ["ش", "س", "ي", "ب", "ل", "ا", "ت", "ن", "م", "ك", "ط"],
        ["⌫", "ء", "ر", "لا", "و", "ز", "ظ", "ذ", "د"]
    ]

    private var extraRows: [[String]] {
        [
            SignAlphabet.numbers.map { String($0) },
            ["⌫"] + SignAlphabet.extraLetters.map { String($0) }
        ]
    }

    private var hasMissingImages: Bool {
        (SignAlphabet.extraLetters + SignAlphabet.numbers).contains { SignAlphabet.image(for: $0) == nil }
    }

    private func label(_ arabic: String, _ english: String) -> String {
        settings.language.isArabic ? arabic : english
    }

    var body: some View {
        VStack(spacing: 7) {
            if showsExtras && hasMissingImages {
                Text(verbatim: label("الحروف التي لا تتوفر لها صور تُعرض كنص فقط.",
                                     "Letters without sign images are shown as text."))
                    .font(.caption)
                    .foregroundStyle(Theme.secondaryText)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            VStack(spacing: 5) {
                ForEach(Array((showsExtras ? extraRows : letterRows).enumerated()), id: \.offset) { row in
                    keyRow(row.element)
                }
            }
            .environment(\.layoutDirection, .leftToRight)
            HStack(spacing: 8) {
                Button {
                    showsExtras.toggle()
                } label: {
                    Text(verbatim: showsExtras ? label("أ ب ت", "ABC") : "١٢٣ / أَ")
                        .font(.caption.bold())
                        .frame(minWidth: 56, minHeight: 44)
                        .background(Theme.softFill, in: RoundedRectangle(cornerRadius: 10))
                }
                .accessibilityLabel(Text(verbatim: label("تبديل الحروف والأرقام", "Switch letters and numbers")))
                Button {
                    text.append(" ")
                } label: {
                    Text(verbatim: label("مسافة", "Space"))
                        .font(.subheadline.weight(.medium))
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(Theme.softFill, in: RoundedRectangle(cornerRadius: 10))
                }
                Button {
                    text = ""
                } label: {
                    Image(systemName: "trash")
                        .font(.subheadline.weight(.semibold))
                        .frame(width: 44, height: 44)
                        .background(Theme.softFill, in: RoundedRectangle(cornerRadius: 10))
                }
                .accessibilityLabel(Text(verbatim: label("مسح الرسالة", "Clear message")))
                .disabled(text.isEmpty)
                .opacity(text.isEmpty ? 0.5 : 1)
            }
            .buttonStyle(SignKeyPressStyle())
            .foregroundStyle(Theme.onSoftFill)
            .environment(\.layoutDirection, .leftToRight)
        }
        .padding(8)
        .background(Theme.softFill.opacity(0.32), in: RoundedRectangle(cornerRadius: 18))
    }

    private func keyRow(_ keys: [String]) -> some View {
        GeometryReader { geometry in
            let spacing: CGFloat = 3
            let width = max(1, (geometry.size.width - CGFloat(keys.count - 1) * spacing) / CGFloat(keys.count))
            if typeSize.isAccessibilitySize {
                // Allow larger touch areas at accessibility text sizes.
                ScrollView(.horizontal, showsIndicators: false) {
                    keyButtons(keys, width: max(44, width), spacing: spacing)
                }
            } else {
                keyButtons(keys, width: width, spacing: spacing)
            }
        }
        .frame(height: 67)
    }

    private func keyButtons(_ keys: [String], width: CGFloat, spacing: CGFloat) -> some View {
        HStack(spacing: spacing) {
            ForEach(keys, id: \.self) { key in
                if key == "⌫" {
                    // Backspace stays on the physical right of the last row.
                    Button {
                        if !text.isEmpty { text.removeLast() }
                    } label: {
                        Image(systemName: "delete.left")
                            .font(.title3.weight(.medium))
                            .foregroundStyle(Theme.onSoftFill)
                            .frame(width: width, height: 67)
                            .background(Theme.softFill, in: RoundedRectangle(cornerRadius: 11))
                            .overlay {
                                RoundedRectangle(cornerRadius: 11)
                                    .strokeBorder(Theme.brand.opacity(0.18), lineWidth: 1)
                            }
                    }
                    .buttonStyle(SignKeyPressStyle())
                    .accessibilityLabel(Text(verbatim: label("حذف حرف", "Delete character")))
                    .disabled(text.isEmpty)
                    .opacity(text.isEmpty ? 0.5 : 1)
                } else {
                    Button {
                        text.append(contentsOf: key)
                    } label: {
                        SignKeyboardKey(title: key)
                            .frame(width: width)
                            .clipped()
                    }
                    .buttonStyle(SignKeyPressStyle())
                    .accessibilityLabel(Text(verbatim: key))
                    .accessibilityHint(Text(verbatim: key.contains { SignAlphabet.image(for: $0) == nil }
                                            ? label("حرف دون صورة إشارة", "No sign image available")
                                            : ""))
                }
            }
        }
    }
}

private struct SignKeyPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.94 : 1)
            .opacity(configuration.isPressed ? 0.75 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

/// Shows the actual spelling, including spaces and unsupported characters as text.
/// No request is sent over the network.
struct SignTextView: View {
    let text: String
    @Environment(AppSettings.self) private var settings

    private var characters: [Character] { SignAlphabet.characters(in: text) }
    private var hasMissingImages: Bool {
        characters.contains { !$0.isWhitespace && SignAlphabet.image(for: $0) == nil }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(verbatim: settings.language.isArabic ? "تهجئة الحروف بالإشارة" : "Sign fingerspelling")
                .font(.caption.weight(.semibold))
                .foregroundStyle(Theme.secondaryText)

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 50, maximum: 74), spacing: 6)], spacing: 6) {
                ForEach(Array(characters.enumerated()), id: \.offset) { item in
                    if item.element.isWhitespace {
                        Color.clear
                            .frame(height: 52)
                            .accessibilityHidden(true)
                    } else {
                        SignLetterTile(letter: item.element, imageHeight: 34)
                            .frame(minHeight: 52)
                            .background(Theme.tile, in: RoundedRectangle(cornerRadius: 10))
                    }
                }
            }
            .environment(\.layoutDirection, .rightToLeft)

            if hasMissingImages {
                Text(verbatim: settings.language.isArabic
                     ? "بعض الرموز أو الحروف لا تتوفر لها صور؛ تظهر كنص."
                     : "Some characters have no sign image and are shown as text.")
                    .font(.caption2)
                    .foregroundStyle(Theme.secondaryText)
            }
        }
        .padding(10)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 12))
    }
}
