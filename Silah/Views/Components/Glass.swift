import SwiftUI

/// The page behind every screen.
struct PageBackground: View {
    init() {}

    var body: some View {
        Theme.background
            .ignoresSafeArea()
            .accessibilityHidden(true)
    }
}

/// A card surface. Dark mode adds a faint light edge, because shadows don't show on a dark page.
struct GlassSurface<Outline: Shape>: View {
    var shape: Outline
    @Environment(\.colorScheme) private var colorScheme

    init(shape: Outline) {
        self.shape = shape
    }

    var body: some View {
        if colorScheme == .dark {
            ZStack {
                shape.fill(Theme.card)
                shape.stroke(Color.white.opacity(0.12), lineWidth: 1)
            }
        } else {
            shape.fill(Theme.card)
                .shadow(color: .black.opacity(0.16), radius: 5, y: 3)
        }
    }
}

extension View {
    func glass<Outline: Shape>(in shape: Outline) -> some View {
        background { GlassSurface(shape: shape) }
    }
}
