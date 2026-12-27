import SwiftUI

/// Speaking cards and Settings, always at the top of the main screens.
struct TopBar: View {
    @Environment(RootViewModel.self) private var root

    var body: some View {
        HStack {
            Spacer()
            HStack(spacing: 8) {
                BarButton(title: "Speaking cards", symbol: "square.grid.2x2.fill") { root.page = .phrases }
                    .guideTarget(.cards, in: root.guide)
                BarButton(title: "Settings", symbol: "gearshape.fill") { root.page = .settings }
                    .guideTarget(.settings, in: root.guide)
            }
            .barBackground()
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 8)
    }
}

struct BarButton: View {
    var title: LocalizedStringKey
    var symbol: String
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 21))
                .foregroundStyle(Theme.brand)
                .frame(width: 48, height: 48)
                .contentShape(Rectangle())
        }
        .accessibilityLabel(Text(title))
        .accessibilityShowsLargeContentViewer {
            Label(title, systemImage: symbol)
        }
    }
}

extension View {
    func barBackground() -> some View {
        padding(.horizontal, 8)
            .glass(in: Capsule())
    }
}

/// Fills the screen, and scrolls only when large text or the keyboard needs the room.
struct FittingPage<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        GeometryReader { proxy in
            ScrollView {
                VStack(spacing: 0) { content }
                    .frame(maxWidth: .infinity, minHeight: proxy.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
            .scrollDismissesKeyboard(.interactively)
        }
    }
}

/// The white panel that rises from the bottom edge.
struct BottomPanel<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 18) { content }
            .padding(24)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(alignment: .top) {
                // Reaches past the bottom edge, so no gap shows under the panel.
                GlassSurface(shape: UnevenRoundedRectangle(topLeadingRadius: 20, topTrailingRadius: 20))
                    .padding(.bottom, -200)
            }
            .padding(.horizontal, 16)
    }
}

/// A small note that starts with an apricot asterisk.
struct Note: View {
    var text: LocalizedStringKey

    var body: some View {
        Label {
            Text(text).foregroundStyle(Theme.secondaryText)
        } icon: {
            Image(systemName: "asterisk").font(.system(size: 13)).foregroundStyle(Theme.apricot)
        }
        .font(.footnote)
    }
}

struct CloseButton: View {
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "xmark")
                .font(.system(size: 17, weight: .medium))
                .foregroundStyle(Theme.text)
                .frame(width: 44, height: 44)
                .background(Theme.softFill, in: Circle())
        }
        .accessibilityLabel(Text("Close"))
    }
}
