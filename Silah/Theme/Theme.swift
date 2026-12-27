import SwiftUI

/// Colors come from the asset catalog, each with a light and a dark version.
enum Theme {
    static let background = Color("AppBackground")
    static let card = Color("CardBackground")
    static let text = Color("TextPrimary")
    static let secondaryText = Color("TextSecondary")
    static let brand = Color("Brand")
    /// Save and Start: dark purple in both modes.
    static let strongFill = Color("StrongFill")
    static let strongFillPressed = Color("StrongFillPressed")
    static let softFill = Color("SoftFill")
    static let softFillPressed = Color("SoftFillPressed")
    static let onSoftFill = Color("OnSoftFill")
    static let lavender = Color("Lavender")
    static let onLavender = Color("OnLavender")
    static let tile = Color("Tile")
    static let selectedTile = Color("SelectedTile")
    static let onSelectedTile = Color("OnSelectedTile")
    static let input = Color("InputBackground")
    static let apricot = Color("Apricot")
    static let sand = Color("Sand")
    static let warning = Color("Warning")
    static let pulse = Color("Pulse")
    static let toast = Color("Toast")
    static let mint = Color("Mint")
    static let orb = Color("Orb")
    static let ticketFill = Color("TicketFill")
    static let ticketStub = Color("TicketStub")
    static let ticketLine = Color("TicketLine")

    // The logo and splash screen look the same in light and dark mode.
    static let nightTop = Color(red: 0.349, green: 0.267, blue: 0.541)
    static let paper = Color(red: 0.973, green: 0.973, blue: 0.961)
    static let lilacPaper = Color(red: 0.910, green: 0.898, blue: 0.969)
    static let lilac = Color(red: 0.753, green: 0.737, blue: 0.875)
    static let ink = Color(red: 0.180, green: 0.192, blue: 0.267)
}

struct AppButtonStyle: ButtonStyle {
    enum Kind {
        case strong, soft, outline, plain
    }

    var kind: Kind
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: 10)
        configuration.label
            .font(.title3.weight(.medium))
            .multilineTextAlignment(.center)
            .minimumScaleFactor(0.7)
            .foregroundStyle(kind == .strong ? Theme.paper : Theme.onSoftFill)
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(fill(isPressed: configuration.isPressed), in: shape)
            .overlay {
                if kind == .outline { shape.stroke(Theme.lavender, lineWidth: 1.5) }
            }
            .contentShape(shape)
            .shadow(color: .black.opacity(0.12), radius: 3, y: 2)
            .opacity(isEnabled ? 1 : 0.5)
    }

    private func fill(isPressed: Bool) -> Color {
        switch kind {
        case .strong: isPressed ? Theme.strongFillPressed : Theme.strongFill
        case .soft: isPressed ? Theme.softFillPressed : Theme.softFill
        case .outline, .plain: isPressed ? Theme.softFillPressed : Theme.card
        }
    }
}

extension ButtonStyle where Self == AppButtonStyle {
    static func app(_ kind: AppButtonStyle.Kind) -> AppButtonStyle { AppButtonStyle(kind: kind) }
}

/// A tile that gets darker when pressed or selected: lavender in light mode, and the darkest purple
/// in dark mode. It never gains a border.
struct TileButtonStyle: ButtonStyle {
    var isSelected = false

    func makeBody(configuration: Configuration) -> some View {
        let isDarker = isSelected || configuration.isPressed
        let shape = RoundedRectangle(cornerRadius: 10)
        configuration.label
            .fontWeight(isSelected ? .semibold : .regular)
            .foregroundStyle(isDarker ? Theme.onSelectedTile : Theme.onSoftFill)
            .background {
                shape.fill(isDarker ? Theme.selectedTile : Theme.tile)
                    .shadow(color: .black.opacity(0.14), radius: 3, y: 1)
            }
            .contentShape(shape)
            .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// A row of tiles where one is selected.
struct ChoiceRow<Option: Hashable & Identifiable>: View {
    var options: [Option]
    @Binding var selection: Option
    var label: (Option) -> Text

    @Environment(\.dynamicTypeSize) private var typeSize

    init(options: [Option], selection: Binding<Option>, label: @escaping (Option) -> Text) {
        self.options = options
        _selection = selection
        self.label = label
    }

    var body: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: 12))
            : AnyLayout(HStackLayout(spacing: 12))
        layout {
            ForEach(options) { option in
                Button { selection = option } label: {
                    label(option)
                        .font(.body)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .padding(.horizontal, 6)
                        .frame(maxWidth: .infinity, minHeight: 48)
                }
                .buttonStyle(TileButtonStyle(isSelected: selection == option))
            }
        }
    }
}

/// Back button, title and symbol at the top of a full-screen page.
struct PageHeader: View {
    var title: LocalizedStringKey
    var symbol: String
    var onBack: (() -> Void)?

    @Environment(\.dismiss) private var dismiss

    init(title: LocalizedStringKey, symbol: String, onBack: (() -> Void)? = nil) {
        self.title = title
        self.symbol = symbol
        self.onBack = onBack
    }

    var body: some View {
        HStack {
            Button {
                if let onBack { onBack() } else { dismiss() }
            } label: {
                Image(systemName: "chevron.backward")
                    .font(.system(size: 22))
                    .foregroundStyle(Theme.brand)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel(Text("Back"))
            Text(title)
                .font(.largeTitle.bold())
                .foregroundStyle(Theme.text)
                .minimumScaleFactor(0.5)
                .lineLimit(1)
                .frame(maxWidth: .infinity)
                .accessibilityAddTraits(.isHeader)
            Image(systemName: symbol)
                .font(.system(size: 34))
                .foregroundStyle(Theme.brand)
                .frame(width: 44, height: 44)
                .accessibilityHidden(true)
        }
    }
}

/// Places two buttons side by side, or stacked when large text doesn't fit.
struct ButtonPair<Content: View>: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    @ViewBuilder var content: Content

    var body: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: 16))
            : AnyLayout(HStackLayout(spacing: 24))
        layout { content }
    }
}

struct Card<Content: View>: View {
    var title: LocalizedStringKey
    var symbol: String
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label {
                Text(title).foregroundStyle(Theme.text)
            } icon: {
                Image(systemName: symbol).font(.system(size: 22)).foregroundStyle(Theme.brand)
            }
            .font(.title2.weight(.medium))
            .accessibilityAddTraits(.isHeader)
            content
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glass(in: RoundedRectangle(cornerRadius: 20))
    }
}

struct AppTextField: View {
    var title: LocalizedStringKey
    var prompt: LocalizedStringKey
    @Binding var text: String
    var showsClear = false

    var body: some View {
        HStack(spacing: 8) {
            field
            if showsClear && !text.isEmpty {
                Button { text = "" } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 17))
                        .foregroundStyle(Theme.secondaryText)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .padding(.vertical, -10)
                .padding(.trailing, -12)
                .accessibilityLabel(Text("Clear"))
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .frame(minHeight: 48)
        .background(Theme.input, in: RoundedRectangle(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(Theme.lavender, lineWidth: 1.5))
    }

    private var field: some View {
        TextField(title, text: $text, prompt: Text(verbatim: ""))
            .font(.title3)
            .foregroundStyle(Theme.text)
            .autocorrectionDisabled()
            // Drawn here instead of by the field, so it always starts from the right in Arabic.
            .background(alignment: .leading) {
                if text.isEmpty {
                    Text(prompt)
                        .font(.title3)
                        .foregroundStyle(Theme.secondaryText)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .accessibilityHidden(true)
                }
            }
            .accessibilityLabel(Text(title))
    }
}
