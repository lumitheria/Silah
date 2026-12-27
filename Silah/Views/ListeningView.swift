import SwiftUI

/// Keep the team's listening design and connect the real speech service.
struct ListeningView: View {
    @StateObject private var viewModel: ListeningViewModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @State private var hasAppeared = false
    @State private var showSettings = false
    @State private var openingNext = false

    private let onOpenCards: (() -> Void)?
    private let onOpenConversation: ((SilaDetectedCall) -> Void)?

    init(
        target: String,
        waitType: WaitType = .name,
        onOpenCards: (() -> Void)? = nil,
        onOpenConversation: ((SilaDetectedCall) -> Void)? = nil
    ) {
        _viewModel = StateObject(wrappedValue: ListeningViewModel(
            target: target, waitType: waitType
        ))
        self.onOpenCards = onOpenCards
        self.onOpenConversation = onOpenConversation
    }

    var body: some View {
        ZStack {
            Color.silaBackground.ignoresSafeArea()

            ScrollView {
                VStack(spacing: 20) {
                    Spacer(minLength: 12)

                    PulsingMicButton(isListening: viewModel.isListening,
                                     action: viewModel.toggle)
                        .disabled(viewModel.isBusy || openingNext)

                    if viewModel.isBusy {
                        ProgressView()
                        Text("جاري التجهيز...")
                            .font(.headline)
                    } else {
                        Text(viewModel.isListening
                             ? "نسمع: \(viewModel.target)" : "الاستماع متوقف")
                            .font(.title2.weight(.semibold))
                            .foregroundStyle(.primary)
                    }

                    if !viewModel.isBusy && !viewModel.isListening &&
                        !["Ready", "Stopped"].contains(viewModel.status) {
                        Text(viewModel.status)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    }

                    if let call = viewModel.detectedCall {
                        detectedCard(call)
                    }

                    Spacer(minLength: 10)

                    HStack(alignment: .top, spacing: 6) {
                        Image(systemName: "asterisk")
                            .font(.caption)
                            .foregroundStyle(Color(hex: 0xEF9D7F))
                        Text("نستمع للنداء وننبهك وفق إعداداتك عند اكتشاف نداء محتمل.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.horizontal, 24)

                    SoftButton(title: "إيقاف الاستماع") {
                        navigateAfterStopping { dismiss() }
                    }
                    .padding(.horizontal, 24)
                    .disabled(openingNext || viewModel.isBusy)

                    HStack {
                        BottomToolbar(
                            onSettings: { navigateAfterStopping { showSettings = true } },
                            onMessages: cardsAction
                        )
                        Spacer()
                    }
                    .disabled(openingNext || viewModel.isBusy)
                    .padding(.horizontal, 24)
                    .padding(.bottom, 8)
                }
                .padding(.top, 8)
                .padding(.bottom, 12)
            }
            .scrollIndicators(.hidden)
        }
        .navigationBarBackButtonHidden(true)
        .onAppear {
            guard !hasAppeared else { return }
            hasAppeared = true
            // The actual device starts only after selecting a target in HomeView.
            if ProcessInfo.processInfo.environment["XCODE_RUNNING_FOR_PREVIEWS"] != "1" {
                viewModel.start()
            }
        }
        .onDisappear { viewModel.stop() }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active { viewModel.cancelAlerts() }
            if phase == .background { viewModel.stop() }
        }
        .sheet(isPresented: $showSettings) {
            ContentView()
        }
    }

    private var cardsAction: (() -> Void)? {
        guard let onOpenCards else { return nil }
        return { navigateAfterStopping(onOpenCards) }
    }

    private func navigateAfterStopping(_ action: @escaping () -> Void) {
        guard !openingNext, !viewModel.isBusy else { return }
        openingNext = true
        Task {
            await viewModel.stopAndWait()
            openingNext = false
            action()
        }
    }

    private func detectedCard(_ call: SilaDetectedCall) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("تم اكتشاف نداء محتمل", systemImage: "bell.badge")
                .font(.headline)
                .foregroundStyle(Color.silaPrimary)

            Text(highlightedText(call))
                .font(.system(size: 20))
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)

            Text("يرجى التحقق من أن النداء لك.")
                .font(.caption)
                .foregroundStyle(.secondary)

            if let onOpenConversation {
                Button {
                    navigateAfterStopping { onOpenConversation(call) }
                } label: {
                    Label("التحقق من النداء", systemImage: "bubble.left.and.bubble.right")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(Color.silaPrimary, in: RoundedRectangle(cornerRadius: 12))
                }
                .buttonStyle(.plain)
                .disabled(openingNext || viewModel.isBusy)
            }
        }
        .padding(18)
        .background(.white, in: RoundedRectangle(cornerRadius: 22))
        .environment(\.colorScheme, .light)
        .padding(.horizontal, 24)
    }

    private func highlightedText(_ call: SilaDetectedCall) -> AttributedString {
        var result = AttributedString(call.matchedText)
        result.font = .system(size: 20, weight: .bold)
        result.foregroundColor = Color.silaPrimary
        result.backgroundColor = Color.silaSoft
        var rest = AttributedString(call.continuation)
        rest.foregroundColor = .black
        result.append(rest)
        return result
    }
}

#Preview {
    NavigationStack { ListeningView(target: "حنين") }
        .environment(\.layoutDirection, .rightToLeft)
}
