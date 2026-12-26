import SwiftUI
import Foundation

// The team can receive this value without depending on the speech service.
struct SilaDetectedCall: Hashable {
    enum Kind: String, Hashable {
        case name
        case number
    }

    let kind: Kind
    let expectedValue: String
    let matchedText: String
    let continuation: String

    var transcript: String { matchedText + continuation }
}

// Onboarding only; the team owns HomeView and ListeningView.
struct SilaFlowView: View {
    private enum Screen { case splash, welcome, home }
    @State private var screen: Screen = .splash
    @State private var name = ""
    @State private var showSplashText = false
    @State private var showWelcomeText = false
    @State private var showCard = false
    @FocusState private var isNameFocused: Bool
    @Namespace private var logoAnimation
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme
    private let storage = NameStorage()

    var onOpenCards: (() -> Void)? = nil
    var onOpenConversation: ((SilaDetectedCall) -> Void)? = nil

    // MARK: - Colors
    private var isDark: Bool { colorScheme == .dark }

    private var background: Color {
        isDark
            ? Color(red: 43.0 / 255, green: 46.0 / 255, blue: 63.0 / 255)
            : Color(red: 243.0 / 255, green: 242.0 / 255, blue: 242.0 / 255)
    }

    private var pageText: Color {
        isDark ? .white : darkColor
    }

    private var pageSecondary: Color {
        isDark ? .white.opacity(0.78) : darkColor.opacity(0.70)
    }

    private var primaryButtonBackground: Color {
        isDark ? Color(red: 86.0 / 255, green: 66.0 / 255, blue: 130.0 / 255) : lightPurple
    }

    private var primaryButtonText: Color {
        isDark ? .white : purple
    }
    private let purple = Color(
        red: 103.0 / 255,
        green: 83.0 / 255,
        blue: 146.0 / 255
    )
    private let lightPurple = Color(
        red: 214.0 / 255,
        green: 211.0 / 255,
        blue: 231.0 / 255
    )
    private let darkColor = Color(
        red: 45.0 / 255,
        green: 48.0 / 255,
        blue: 65.0 / 255
    )
    private var cleanName: String {
        name.trimmingCharacters(
            in: .whitespacesAndNewlines
        )
    }

    var body: some View {
        ZStack {
            background.ignoresSafeArea()
            switch screen {
            case .splash:
                splashScreen.transition(.identity)
            case .welcome:
                welcomeScreen.transition(.identity)
            case .home:
                HomeView(onOpenCards: onOpenCards,
                         onOpenConversation: onOpenConversation)
                    .transition(.opacity)
            }
        }
        .fontDesign(.default)
    }

    // MARK: - Splash Screen
    private var splashScreen: some View {
        VStack(spacing: 14) {
            SilaAnimatedLogo(animated: true)
                .scaleEffect(1.13)
                .padding(.vertical, 12)
                .matchedGeometryEffect(
                    id: "SilaLogo",
                    in: logoAnimation
                )
            Text("« صِلة... لا تراقب، إحنا نسمع عنك »")
                .font(
                    .system(size: 13, weight: .semibold)
                )
                .foregroundStyle(
                    isDark ? .white : Color(
                        red: 119.0 / 255,
                        green: 156.0 / 255,
                        blue: 183.0 / 255
                    )
                )
                .multilineTextAlignment(.center)
                .opacity(showSplashText ? 1 : 0.75)
                .offset(y: showSplashText ? 0 : 8)
        }
        .padding(.horizontal, 24)
        .frame(
            maxWidth: .infinity,
            maxHeight: .infinity
        )
        .contentShape(Rectangle())
        // تخطي شاشة البداية عند الضغط
        .onTapGesture {
            openWelcome()
        }
        .accessibilityAction {
            openWelcome()
        }
        .onAppear {
            withAnimation(
                reduceMotion
                ? nil
                : .easeOut(duration: 0.4).delay(1)
            ) {
                showSplashText = true
            }
        }
        // الانتقال التلقائي
        .task {
            do {
                try await Task.sleep(
                    for: .seconds(3.2)
                )
                openWelcome()
            } catch {
                return
            }
        }
    }

    // MARK: - Open Welcome
    private func openWelcome() {
        guard screen == .splash else { return }
        name = storage.primaryName
        if !name.isEmpty && !storage.load().contains(name) { storage.add(name) }
        withAnimation(
            reduceMotion
            ? nil
            : .spring(
                response: 0.85,
                dampingFraction: 0.85
            )
        ) {
            screen = storage.primaryName.isEmpty
                ? .welcome
                : .home
        }
    }

    // MARK: - Welcome Screen
    private var welcomeScreen: some View {
        ScrollView {
            VStack(spacing: 0) {
                Spacer(minLength: 85)
                SilaAnimatedLogo()
                    .scaleEffect(1.13)
                    .padding(.vertical, 12)
                    .matchedGeometryEffect(
                        id: "SilaLogo",
                        in: logoAnimation
                    )
                VStack(spacing: 14) {
                    Text("أهلاً بك")
                        .font(
                            .system(
                                size: 38,
                                weight: .bold
                            )
                        )
                        .foregroundStyle(pageText)
                    Text("""
                    نستمع إلى النداء نيابةً عنك، وننبهك بالاهتزاز
                    عندما يُنادى اسمك
                    """)
                    .font(.system(size: 14))
                    .foregroundStyle(pageSecondary)
                    .multilineTextAlignment(.center)
                    .lineSpacing(4)
                }
                .padding(.top, 38)
                .padding(.horizontal, 20)
                .opacity(showWelcomeText ? 1 : 0)
                .offset(y: showWelcomeText ? 0 : 15)
                Spacer(minLength: 60)
                nameCard
                    .opacity(showCard ? 1 : 0)
                    .offset(y: showCard ? 0 : 65)
            }
            .padding(.horizontal, 24)
            .containerRelativeFrame(.vertical) {
                height, _ in
                max(height, 740)
            }
        }
        .scrollIndicators(.hidden)
        .scrollDismissesKeyboard(.interactively)
        .onAppear {
            name = storage.primaryName
            withAnimation(
                reduceMotion
                ? nil
                : .easeOut(duration: 0.45).delay(0.2)
            ) {
                showWelcomeText = true
            }
            withAnimation(
                reduceMotion
                ? nil
                : .spring(
                    response: 0.65,
                    dampingFraction: 0.85
                )
                .delay(0.3)
            ) {
                showCard = true
            }
        }
    }

    // MARK: - Name Card
    private var nameCard: some View {
        VStack(spacing: 16) {
            TextField("اكتب اسمك", text: $name)
                .font(.system(size: 15))
                .multilineTextAlignment(.trailing)
                .padding(.horizontal, 16)
                .frame(height: 48)
                .background(.white)
                .clipShape(
                    RoundedRectangle(cornerRadius: 10)
                )
                .overlay {
                    RoundedRectangle(cornerRadius: 10)
                        .strokeBorder(
                            lightPurple,
                            lineWidth: 1
                        )
                }
                .shadow(
                    color: .black.opacity(0.04),
                    radius: 5,
                    y: 3
                )
                .focused($isNameFocused)
                .submitLabel(.done)
                .onSubmit {
                    isNameFocused = false
                }
            HStack(spacing: 6) {
                Spacer()
                Text("نستخدمه للتعرف على اسمك عند النداء والحفظ التلقائي")
                    .font(.system(size: 11))
                    .foregroundStyle(.gray)
                    .multilineTextAlignment(.trailing)
                Image(systemName: "asterisk")
                    .font(
                        .system(size: 11, weight: .bold)
                    )
                    .foregroundStyle(
                        Color(
                            red: 235.0 / 255,
                            green: 203.0 / 255,
                            blue: 169.0 / 255
                        )
                    )
            }
            // Start Button
            Button {
                saveName()
            } label: {
                Text("ابدأ")
                    .font(.system(size: 24, weight: .medium))
                    .foregroundStyle(primaryButtonText)
                    .frame(maxWidth: .infinity)
                    .frame(height: 50)
                    .background(primaryButtonBackground)
                    .clipShape(
                        RoundedRectangle(cornerRadius: 10)
                    )
            }
            .buttonStyle(.plain)
            .disabled(cleanName.isEmpty)
            .opacity(cleanName.isEmpty ? 0.65 : 1)

        }
        .padding(24)
        .background(.white)
        .clipShape(
            RoundedRectangle(cornerRadius: 28)
        )
        .environment(\.colorScheme, .light)
    }

    private func saveName() {
        guard !cleanName.isEmpty else { return }
        storage.setPrimaryName(cleanName)
        isNameFocused = false
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.5)) {
            screen = .home
        }
    }
}
