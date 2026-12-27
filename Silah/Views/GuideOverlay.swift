import SwiftUI

/// Dims the screen except for a circle of light around one button, with a short explanation.
struct GuideOverlay: View {
    @Environment(RootViewModel.self) private var root
    @Environment(AppSettings.self) private var settings
    @Environment(\.layoutDirection) private var layoutDirection
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AccessibilityFocusState private var isTextFocused: Bool
    var step: GuideViewModel.Step

    init(step: GuideViewModel.Step) {
        self.step = step
    }

    var body: some View {
        GeometryReader { proxy in
            let hole = holeFrame(in: proxy)
            let isTextBelow = hole.midY < proxy.size.height * 0.55
            ZStack(alignment: isTextBelow ? .top : .bottom) {
                ZStack {
                    Color.black.opacity(0.7)
                    // Cuts the light out of the dark layer. The soft edge leaves no visible outline.
                    Spotlight(hole: hole)
                        .fill(Color.black)
                        .blur(radius: 3)
                        .blendMode(.destinationOut)
                }
                .compositingGroup()
                .contentShape(Rectangle())
                .onTapGesture(perform: next)
                .accessibilityHidden(true)
                explanation
                    .environment(\.layoutDirection, layoutDirection)
                    .padding(.horizontal, 24)
                    .padding(.top, isTextBelow ? hole.maxY + 12 : 0)
                    .padding(.bottom, isTextBelow ? 0 : proxy.size.height - hole.minY + 12)
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
            .animation(reduceMotion ? nil : .spring(duration: 0.5), value: hole)
        }
        // The button positions are measured from the left edge in both languages.
        .environment(\.layoutDirection, .leftToRight)
        .ignoresSafeArea()
        .accessibilityAddTraits(.isModal)
        .onAppear { isTextFocused = true }
        .onChange(of: step) { isTextFocused = true }
    }

    private var explanation: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(step.message)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(Theme.text)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityFocused($isTextFocused)
            HStack(spacing: 20) {
                Text(verbatim: "\(step.rawValue + 1)/\(GuideViewModel.Step.allCases.count)")
                    .foregroundStyle(Theme.secondaryText)
                    .accessibilityLabel(Text("Step \(step.rawValue + 1) of \(GuideViewModel.Step.allCases.count)"))
                Spacer(minLength: 0)
                if !root.guide.isLast {
                    Button { root.guide.finish(settings: settings) } label: {
                        Text("Skip").frame(minHeight: 44).contentShape(Rectangle())
                    }
                    .foregroundStyle(Theme.secondaryText)
                }
                Button(action: next) {
                    Group {
                        if root.guide.isLast { Text("Let's start") } else { Text("Next") }
                    }
                    .fontWeight(.semibold)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .foregroundStyle(Theme.brand)
            }
            .font(.footnote)
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 16)
        .padding(.top, 14)
        .padding(.bottom, 4)
        .frame(maxWidth: 270)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 16))
    }

    private func next() {
        root.guide.next(settings: settings)
    }

    /// A small light that hugs the button: a circle, or stretched over a wide one.
    private func holeFrame(in proxy: GeometryProxy) -> CGRect {
        let origin = proxy.frame(in: .global).origin
        guard let frame = root.guide.frames[step] else {
            return CGRect(x: proxy.size.width / 2, y: proxy.size.height * 0.4, width: 0, height: 0)
        }
        // Only the purple disc of the microphone, without the rings around it.
        let inset = step == .microphone ? frame.width * 0.1 : 0
        return frame.offsetBy(dx: -origin.x, dy: -origin.y).insetBy(dx: inset, dy: inset)
    }
}

private extension GuideViewModel.Step {
    var message: LocalizedStringKey {
        switch self {
        case .microphone: "Tap the microphone to begin."
        case .waitType: "Are you waiting with a name or a number?"
        case .field: "Write it here."
        case .start: "Tap Start. We'll listen and alert you when you're called."
        case .cards: "Ready cards to show to the people around you."
        case .settings: "Change the alert, text size and colors here."
        }
    }
}

private typealias RectParts = AnimatablePair<AnimatablePair<CGFloat, CGFloat>, AnimatablePair<CGFloat, CGFloat>>

private extension CGRect {
    var parts: RectParts {
        get { AnimatablePair(AnimatablePair(origin.x, origin.y), AnimatablePair(size.width, size.height)) }
        set {
            origin = CGPoint(x: newValue.first.first, y: newValue.first.second)
            size = CGSize(width: newValue.second.first, height: newValue.second.second)
        }
    }

    var capsulePath: Path {
        let area = CGRect(x: minX, y: minY, width: max(width, 0), height: max(height, 0))
        return Path(roundedRect: area, cornerRadius: min(area.width, area.height) / 2)
    }
}

private struct Spotlight: Shape {
    var hole: CGRect

    var animatableData: RectParts {
        get { hole.parts }
        set { hole.parts = newValue }
    }

    func path(in rect: CGRect) -> Path { hole.capsulePath }
}

extension View {
    /// Tells the guide where this button is.
    func guideTarget(_ step: GuideViewModel.Step, in guide: GuideViewModel) -> some View {
        onGeometryChange(for: CGRect.self) { proxy in
            proxy.frame(in: .global)
        } action: { frame in
            guide.setFrame(frame, for: step)
        }
    }
}
