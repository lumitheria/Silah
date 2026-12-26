import SwiftUI
import Foundation
#if os(iOS)
import UIKit
#endif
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

struct SilaFlowView: View {

    // MARK: - Team integration
    // Optional actions keep Sila independent of the team's navigation.
    private let onOpenSettings: (() -> Void)?
    private let onOpenCards: (() -> Void)?
    private let onOpenConversation: ((SilaDetectedCall) -> Void)?

    init(
        onOpenSettings: (() -> Void)? = nil,
        onOpenCards: (() -> Void)? = nil,
        onOpenConversation: ((SilaDetectedCall) -> Void)? = nil,
        onOpenMessages: (() -> Void)? = nil
    ) {
        self.onOpenSettings = onOpenSettings
        // Compatibility with the previous integration.
        self.onOpenCards = onOpenCards ?? onOpenMessages
        self.onOpenConversation = onOpenConversation
    }

    @State private var isFeatureVisible = false
    @Environment(\.scenePhase) private var scenePhase

    // MARK: - Speech Service
    @StateObject private var speech = SilaSpeechService()
    @StateObject private var notifier = SilaCallNotifier()
    @State private var heardTarget = ""
    @State private var heardContinuation = ""
    @State private var hasDetected = false
    @State private var preparingSession = false
    @State private var sessionKind: WaitingKind = .name
    @State private var sessionValue = ""
    @State private var numberCheckTask: Task<Void, Never>?
    @State private var sessionTargets: [String] = []
    @State private var acceptingTranscript = false

    // MARK: - Waiting options
    private enum WaitingKind: String, CaseIterable {
        case name = "الاسم"
        case number = "رقم الدور"
    }

    @State private var showWaitingOptions = false
    @State private var waitingKind: WaitingKind = .name
    @State private var selectedName = ""
    @State private var queueInput = ""
    @State private var addingName = false
    @State private var newName = ""
    @FocusState private var isNewNameFocused: Bool
    @AppStorage("silaExtraNamesJSON") private var extraNamesJSON = "[]"

    // MARK: - Local Storage
    @AppStorage("savedName")
    private var savedName = ""
    @AppStorage("englishAliases")
    private var englishAliases = ""

    // MARK: - Screen States
    @State private var screen: Screen = .splash
    @State private var name = ""
    @State private var showSplashText = false
    @State private var showWelcomeText = false
    @State private var showCard = false
    @FocusState private var isNameFocused: Bool
    @Namespace private var logoAnimation
    @Environment(\.accessibilityReduceMotion)
    private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme
    enum Screen {
        case splash
        case welcome
        case listening
    }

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

    // MARK: - Main View
    var body: some View {
        ZStack {
            background
                .ignoresSafeArea()
            switch screen {
            case .splash:
                splashScreen
                    .transition(.identity)
            case .welcome:
                welcomeScreen
                    .transition(.identity)
            case .listening:
                listeningScreen
                    .transition(.opacity)
            }
        }
        .fontDesign(.default)
        .onAppear {
            isFeatureVisible = true
        }
        .onDisappear {
            isFeatureVisible = false
            notifier.cancelVisualAlert()
            acceptingTranscript = false
            numberCheckTask?.cancel()
            if speech.isListening && !speech.isBusy {
                Task { await speech.stop() }
            }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active {
                notifier.cancelVisualAlert()
            }
        }
        .onChange(of: speech.transcript) { _, text in
            receiveTranscript(text)
        }
        .sheet(isPresented: $showWaitingOptions) {
            waitingOptions
                .fontDesign(.default)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
                .presentationBackground(.white)
                .environment(\.colorScheme, .light)
        }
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
        name = savedName
        withAnimation(
            reduceMotion
            ? nil
            : .spring(
                response: 0.85,
                dampingFraction: 0.85
            )
        ) {
            screen = savedName.isEmpty
                ? .welcome
                : .listening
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
            name = savedName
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

            toolCapsule
                .padding(.top, 4)
        }
        .padding(24)
        .background(.white)
        .clipShape(
            RoundedRectangle(cornerRadius: 28)
        )
        .environment(\.colorScheme, .light)
    }

    // MARK: - Listening Screen

    private var listeningScreen: some View {

        VStack(spacing: 0) {

            toolCapsule

            Text(speech.isListening
                 ? "نسمع لك الآن"
                 : "هل أنت مستعد؟...")
                .font(.system(size: 25, weight: .medium))
                .foregroundStyle(pageText)
                .multilineTextAlignment(.trailing)
                .frame(maxWidth: .infinity, alignment: .trailing)
                .environment(\.layoutDirection, .leftToRight)
                .padding(.top, 42)

            Spacer(minLength: 20)

            Button {
                if speech.isListening {
                    Task { await stopListening() }
                } else {
                    openWaitingOptions()
                }
            } label: {
                SilaListeningOrb(isListening: speech.isListening)
            }
            .buttonStyle(.plain)
            .disabled(speech.isBusy || preparingSession)
            .accessibilityLabel(
                speech.isListening
                ? "إيقاف الاستماع"
                : "بدء الاستماع"
            )

            VStack(spacing: 8) {

                if speech.isBusy || preparingSession {

                    ProgressView()
                        .tint(isDark ? lightPurple : purple)

                    Text("جاري التجهيز...")

                } else {

                    Text(speech.isListening
                         ? "نستمع للنداء: \(sessionValue)"
                         : "اضغط لبدء الاستماع")
                    if speech.isListening {
                        Text("اضغط لإيقاف الاستماع")
                            .font(.caption)
                    }

                    if !speech.isListening &&
                        !["Ready", "Listening", "Stopped"].contains(speech.status) {

                        Text(speech.status)
                            .font(.caption)
                            .multilineTextAlignment(.center)
                    }
                }
            }
            .font(.subheadline)
            .foregroundStyle(pageSecondary)
            .frame(minHeight: 48)
            .padding(.top, 12)

            Spacer(minLength: 20)

            if hasDetected {
                detectedCallCard
                    .transition(.opacity.combined(with: .move(edge: .bottom)))
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 8)
        .padding(.bottom, 20)
    }

    // MARK: - Tool Capsule

    private var toolCapsule: some View {
        HStack(spacing: 0) {
            toolSymbol(
                "gearshape.fill",
                label: "الإعدادات",
                action: onOpenSettings
            )
            toolSymbol(
                "square.grid.2x2.fill",
                label: "البطاقات",
                action: onOpenCards
            )
        }
        .font(.system(size: 20, weight: .semibold, design: .default))
        .symbolRenderingMode(.monochrome)
        .foregroundStyle(Color.white)
        .padding(.horizontal, 7)
        .padding(.vertical, 2)
        .background(
            LinearGradient(
                colors: [
                    Color(red: 0.24, green: 0.26, blue: 0.33),
                    Color(red: 0.18, green: 0.20, blue: 0.27)
                ],
                startPoint: .top,
                endPoint: .bottom
            ),
            in: Capsule()
        )
        .overlay {
            Capsule()
                .strokeBorder(
                    .white.opacity(0.14),
                    lineWidth: 1
                )
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .environment(\.layoutDirection, .leftToRight)
    }

    @ViewBuilder
    private func toolSymbol(
        _ symbol: String,
        label: String,
        action: (() -> Void)?
    ) -> some View {
        if let action {
            Button {
                Task {
                    // Don't leave a live microphone running behind other screens.
                    if speech.isListening {
                        await stopListening()
                    }
                    guard !speech.isListening else { return }
                    action()
                }
            } label: {
                Image(systemName: symbol)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(label)
            .disabled(speech.isBusy || preparingSession)
        } else {
            // Keep the existing non-interactive design until the team
            // passes in its own navigation action.
            Image(systemName: symbol)
                .frame(width: 44, height: 44)
                .accessibilityHidden(true)
        }
    }

    // MARK: - Waiting options

    private var savedNames: [String] {
        let data = Data(extraNamesJSON.utf8)
        let extras = (try? JSONDecoder().decode([String].self, from: data)) ?? []
        var names: [String] = []
        for value in [savedName] + extras {
            if !value.isEmpty && !names.contains(value) {
                names.append(value)
            }
        }
        return names
    }

    private var validQueue: String? {
        let trimmed = queueInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed.count <= 6 else { return nil }
        return canonicalDigits(trimmed)
    }

    private var canStart: Bool {
        waitingKind == .name
            ? !selectedName.isEmpty && !addingName
            : validQueue != nil
    }

    private func openWaitingOptions() {
        if !savedNames.contains(selectedName) {
            selectedName = savedName
        }
        addingName = false
        newName = ""
        showWaitingOptions = true
    }

    private var waitingOptions: some View {

        ScrollView {
            VStack(alignment: .leading, spacing: 20) {

                Text("نوع الانتظار")
                    .font(.title2.bold())
                    .frame(maxWidth: .infinity, alignment: .leading)

                HStack(spacing: 12) {
                    ForEach(WaitingKind.allCases, id: \.self) { kind in
                        Button {
                            withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.2)) {
                                waitingKind = kind
                            }
                        } label: {
                            Text(kind.rawValue)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(
                                    waitingKind == kind ? primaryButtonText : darkColor
                                )
                                .frame(maxWidth: .infinity)
                                .frame(height: 46)
                                .background(
                                    waitingKind == kind ? primaryButtonBackground : .white,
                                    in: RoundedRectangle(cornerRadius: 10)
                                )
                                .overlay {
                                    RoundedRectangle(cornerRadius: 10)
                                        .strokeBorder(lightPurple, lineWidth: 1)
                                }
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(waitingKind == kind ? .isSelected : [])
                    }
                }
                .accessibilityLabel("نوع الانتظار")

                if waitingKind == .name {

                    Text("اختر الاسم")
                        .font(.headline)

                    VStack(spacing: 0) {
                        ForEach(savedNames, id: \.self) { item in
                            Button {
                                selectedName = item
                                addingName = false
                            } label: {
                                HStack(spacing: 12) {
                                    Image(systemName: "person.circle")
                                        .font(.title2)
                                        .foregroundStyle(purple)
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(item)
                                            .foregroundStyle(darkColor)
                                        if item == savedName {
                                            Text("اسمك المسجل")
                                                .font(.caption)
                                                .foregroundStyle(.secondary)
                                        }
                                    }
                                    Spacer()
                                    Image(systemName: selectedName == item
                                          ? "checkmark.circle.fill" : "circle")
                                        .foregroundStyle(selectedName == item ? purple : Color.secondary)
                                }
                                .padding(12)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            if item != savedNames.last { Divider() }
                        }
                    }
                    .background(Color(red: 0.97, green: 0.97, blue: 0.98),
                                in: RoundedRectangle(cornerRadius: 16))
                    .overlay {
                        RoundedRectangle(cornerRadius: 16)
                            .strokeBorder(lightPurple.opacity(0.7), lineWidth: 1)
                    }

                    Button {
                        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.25)) {
                            addingName.toggle()
                        }
                        if addingName {
                            newName = ""
                            isNewNameFocused = true
                        }
                    } label: {
                        Label(addingName ? "إلغاء إضافة الاسم" : "إضافة اسم جديد",
                              systemImage: addingName ? "minus.circle" : "plus.circle")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(purple)
                    }
                    .buttonStyle(.plain)

                    if addingName {
                        HStack {
                            TextField("الاسم الجديد", text: $newName)
                                .textFieldStyle(.roundedBorder)
                                .focused($isNewNameFocused)
                                .submitLabel(.done)
                                .onSubmit { addName() }
                            Button("إضافة") { addName() }
                                .buttonStyle(.borderedProminent)
                                .tint(purple)
                                .disabled(newName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                        }
                    }

                } else {

                    Text("رقم دورك")
                        .font(.headline)

                    TextField("مثال: 58", text: $queueInput)
                        #if os(iOS)
                        .keyboardType(.numberPad)
                        #endif
                        .textFieldStyle(.roundedBorder)
                        .font(.title3)
                        .multilineTextAlignment(.center)

                    if !queueInput.isEmpty && validQueue == nil {
                        Text("أدخل رقمًا يتكون من 1 إلى 6 أرقام")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                Button {
                    guard canStart else { return }
                    let kind = waitingKind
                    let value = kind == .name ? selectedName : (validQueue ?? "")
                    showWaitingOptions = false
                    Task { await startListening(kind: kind, value: value) }
                } label: {
                    Text("ابدأ الاستماع")
                        .font(.headline)
                        .foregroundStyle(primaryButtonText)
                        .frame(maxWidth: .infinity)
                        .frame(height: 54)
                        .background(primaryButtonBackground, in: RoundedRectangle(cornerRadius: 14))
                }
                .buttonStyle(.plain)
                .disabled(!canStart)
                .opacity(canStart ? 1 : 0.45)

            }
            .padding(24)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(.white)
        .environment(\.layoutDirection, .rightToLeft)
        .accessibilityAction(.escape) {
            showWaitingOptions = false
        }
    }

    private func addName() {
        let value = newName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty else { return }
        let existing = savedNames.first { normalize($0) == normalize(value) }
        if let existing {
            selectedName = existing
        } else {
            let extras = savedNames.filter { $0 != savedName } + [value]
            if let data = try? JSONEncoder().encode(extras),
               let json = String(data: data, encoding: .utf8) {
                extraNamesJSON = json
                selectedName = value
            }
        }
        newName = ""
        addingName = false
        isNewNameFocused = false
    }

    // MARK: - Detected call
    private var highlightedCall: AttributedString {
        var first = AttributedString(heardTarget)
        first.font = .system(size: 20, weight: .bold)
        first.foregroundColor = purple
        first.backgroundColor = lightPurple
        var rest = AttributedString(heardContinuation)
        rest.font = .system(size: 20)
        rest.foregroundColor = darkColor
        first.append(rest)
        return first
    }

    private var detectedCallCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("تم اكتشاف نداء محتمل", systemImage: "bell.badge")
                .font(.headline)
                .foregroundStyle(purple)
            ScrollView {
                Text(highlightedCall)
                    .lineSpacing(6)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .textSelection(.enabled)
            }
            .frame(maxHeight: 112)
            Text("يرجى التحقق من أن النداء لك.")
                .font(.caption)
                .foregroundStyle(.secondary)

            if let onOpenConversation {
                Button {
                    Task {
                        guard !speech.isBusy, !preparingSession else { return }
                        // Stop recording before starting the team's conversation.
                        if speech.isListening {
                            await stopListening()
                        }
                        guard !speech.isListening else { return }

                        onOpenConversation(
                            SilaDetectedCall(
                                kind: sessionKind == .name ? .name : .number,
                                expectedValue: sessionValue,
                                matchedText: heardTarget,
                                continuation: heardContinuation
                            )
                        )
                    }
                } label: {
                    Label("التحقق من النداء", systemImage: "bubble.left.and.bubble.right")
                        .font(.system(.subheadline, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(purple, in: RoundedRectangle(cornerRadius: 12))
                }
                .buttonStyle(.plain)
                .disabled(speech.isBusy || preparingSession)
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.white, in: RoundedRectangle(cornerRadius: 22))
        .environment(\.layoutDirection, .rightToLeft)
        .environment(\.colorScheme, .light)
    }

    // MARK: - Save Name Locally
    // NEW: Read aliases automatically from JSON
    private func saveName() {
        guard !cleanName.isEmpty else { return }
        englishAliases = SilaNameMatcher
            .aliases(for: cleanName)
            .joined(separator: ", ")
        savedName = cleanName
        isNameFocused = false
        withAnimation(
            reduceMotion
            ? nil
            : .easeInOut(duration: 0.5)
        ) {
            screen = .listening
        }
    }

    // MARK: - Speech Connection

    private func stopListening() async {
        guard !speech.isBusy else { return }
        numberCheckTask?.cancel()
        await speech.stop()
        acceptingTranscript = false
        numberCheckTask?.cancel()
    }

    private func startListening(kind: WaitingKind, value: String) async {
        guard !preparingSession, !speech.isBusy, !speech.isListening,
              !value.isEmpty else { return }

        preparingSession = true
        defer { preparingSession = false }
        await notifier.prepare()
        guard isFeatureVisible else { return }

        numberCheckTask?.cancel()
        heardTarget = ""
        heardContinuation = ""
        hasDetected = false
        sessionValue = value
        sessionKind = kind

        let aliases: [String]
        if kind == .name {
            aliases = value == savedName
                ? englishAliases.replacingOccurrences(of: "،", with: ",")
                    .components(separatedBy: ",")
                    .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                    .filter { !$0.isEmpty }
                : SilaNameMatcher.aliases(for: value)
        } else {
            aliases = numberAliases(for: value)
        }

        sessionTargets = [value] + aliases
        acceptingTranscript = true

        await speech.start(
            name: value,
            aliases: aliases,
            language: "ar-SA",
            allowNetworkRecognition: false
        )

        if !isFeatureVisible {
            acceptingTranscript = false
            if speech.isListening {
                await speech.stop()
            }
        } else if !speech.isListening {
            acceptingTranscript = false
        }
    }

    // MARK: - Detection
    private func receiveTranscript(_ text: String) {
        guard acceptingTranscript,
              !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }

        // Number hypotheses can grow from 5 to 58. Briefly wait for
        // revisions before delivering the first number alert.
        if sessionKind == .number && !hasDetected {
            numberCheckTask?.cancel()
            numberCheckTask = Task { @MainActor in
                do {
                    try await Task.sleep(for: .milliseconds(800))
                } catch { return }
                guard acceptingTranscript, speech.transcript == text else { return }
                checkCall(in: text)
            }
        } else {
            checkCall(in: text)
        }
    }

    private func checkCall(in text: String) {
        guard acceptingTranscript, let match = matchedRange(in: text) else { return }

        let first = !hasDetected
        let target = String(text[match])
        let continuation = String(text[match.upperBound...])

        // Keep the last valid result if a later ASR revision omits the name.
        if first {
            withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.35)) {
                heardTarget = target
                heardContinuation = continuation
                hasDetected = true
            }
            notifier.notifyCall()
        } else {
            heardTarget = target
            heardContinuation = continuation
        }
    }

    private func canonicalDigits(_ value: String) -> String? {
        var result = ""
        for char in value {
            guard let digit = char.wholeNumberValue, (0...9).contains(digit),
                  char.unicodeScalars.allSatisfy({ CharacterSet.decimalDigits.contains($0) })
            else { return nil }
            result += String(digit)
        }
        guard !result.isEmpty else { return nil }
        let stripped = result.drop(while: { $0 == "0" })
        return stripped.isEmpty ? "0" : String(stripped)
    }

    private func numberAliases(for value: String) -> [String] {
        guard let n = Int(value) else { return [] }
        let formatter = NumberFormatter()
        formatter.numberStyle = .spellOut

        formatter.locale = Locale(identifier: "ar_SA")
        let arabic = formatter.string(from: NSNumber(value: n)) ?? ""
        formatter.locale = Locale(identifier: "en_US")
        let english = formatter.string(from: NSNumber(value: n)) ?? ""

        var colloquial = arabic
        let tens = ["عشرون", "ثلاثون", "أربعون", "خمسون", "ستون",
                    "سبعون", "ثمانون", "تسعون"]
        for word in tens {
            colloquial = colloquial.replacingOccurrences(
                of: word, with: String(word.dropLast(2)) + "ين"
            )
        }
        var aliases = [arabic, colloquial, english].filter { !$0.isEmpty }
        if n == 2 { aliases += ["اثنين", "ثنين"] }
        return Array(Set(aliases))
    }

    // Avoid matching one component of a longer spoken number.
    private func isNumberComponent(_ word: String) -> Bool {
        if canonicalDigits(word) != nil { return true }
        let words = [
            "صفر", "واحد", "واحدة", "اثنان", "اثنين", "اثنتان", "اثنتين", "ثنين",
            "ثلاثة", "ثلاث", "أربعة", "أربع", "خمسة", "خمس", "ستة", "ست",
            "سبعة", "سبع", "ثمانية", "ثمان", "تسعة", "تسع", "عشرة", "عشر",
            "عشرون", "عشرين", "ثلاثون", "ثلاثين", "أربعون", "أربعين",
            "خمسون", "خمسين", "ستون", "ستين", "سبعون", "سبعين",
            "ثمانون", "ثمانين", "تسعون", "تسعين", "مئة", "مائة", "مية",
            "مئتان", "مئتين", "ألف", "ألفان", "ألفين", "آلاف",
            "zero", "one", "two", "three", "four", "five", "six", "seven",
            "eight", "nine", "ten", "eleven", "twelve", "thirteen", "fourteen",
            "fifteen", "sixteen", "seventeen", "eighteen", "nineteen", "twenty",
            "thirty", "forty", "fifty", "sixty", "seventy", "eighty", "ninety",
            "hundred", "thousand"
        ]
        let components = Set(words.map { normalize($0) })
        if components.contains(word) { return true }
        if word.hasPrefix("و") {
            return components.contains(String(word.dropFirst()))
        }
        return false
    }

    private func matchingToken(_ word: String) -> String {
        if sessionKind == .number, let value = canonicalDigits(word) {
            return value
        }
        return normalize(word)
    }

    // Match complete normalized tokens, but keep the ranges of the
    // ORIGINAL transcript so only the spoken name/number is highlighted.
    private func matchedRange(in text: String) -> Range<String.Index>? {
        guard let regex = try? NSRegularExpression(pattern: "[\\p{L}\\p{M}\\p{N}ـ]+") else {
            return nil
        }
        let tokens: [(value: String, range: Range<String.Index>)] =
            regex.matches(in: text, range: NSRange(text.startIndex..., in: text))
                .compactMap { match in
                    guard let range = Range(match.range, in: text) else { return nil }
                    let value = matchingToken(String(text[range]))
                    return value.isEmpty ? nil : (value, range)
                }

        let targets = sessionTargets
            .map { normalize($0).split(separator: " ")
                .map { matchingToken(String($0)) }
                .filter { !$0.isEmpty }
            }
            .filter { !$0.isEmpty }
            .sorted { $0.count > $1.count }

        for start in tokens.indices {
            for target in targets {
                let end = start + target.count
                guard end <= tokens.count else { continue }
                if tokens[start..<end].map({ $0.value }) == target {
                    if sessionKind == .number {
                        if start > 0, isNumberComponent(tokens[start - 1].value) {
                            continue
                        }
                        if end < tokens.count, isNumberComponent(tokens[end].value) {
                            continue
                        }
                        if end + 1 < tokens.count,
                           ["و", "and"].contains(tokens[end].value),
                           isNumberComponent(tokens[end + 1].value) {
                            continue
                        }
                        if start > 1,
                           ["و", "and"].contains(tokens[start - 1].value),
                           isNumberComponent(tokens[start - 2].value) {
                            continue
                        }
                    }
                    return tokens[start].range.lowerBound..<tokens[end - 1].range.upperBound
                }
            }
        }

        return nil
    }

    // MARK: - Text Normalization
    private func normalize(_ text: String) -> String {
        text
            .folding(
                options: [.diacriticInsensitive, .caseInsensitive],
                locale: nil
            )
            .replacingOccurrences(of: "أ", with: "ا")
            .replacingOccurrences(of: "إ", with: "ا")
            .replacingOccurrences(of: "آ", with: "ا")
            .replacingOccurrences(of: "ـ", with: "")
            .lowercased()
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { !$0.isEmpty }
            .map { word in
                if word.hasSuffix("ى") {
                    return String(word.dropLast()) + "ا"
                }
                if word.hasSuffix("ة") {
                    return String(word.dropLast()) + "ه"
                }
                return word
            }
            .joined(separator: " ")
    }
}
#Preview {
    SilaFlowView()
}
