import SwiftUI
import UIKit

struct RootView: View {
    let isStorageTemporary: Bool

    @Environment(QueueViewModel.self) private var queue
    @Environment(RootViewModel.self) private var root
    @Environment(AppSettings.self) private var settings
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.openURL) private var openURL
    @State private var showsCallConfirmation = false
    @AppStorage("hasSeenOnboarding") private var hasSeenOnboarding = false
    init(isStorageTemporary: Bool) {
        self.isStorageTemporary = isStorageTemporary
    }

    var body: some View {
        @Bindable var root = root
        ZStack {
            PageBackground()
            if root.isShowingSplash {
                SplashView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .overlay(alignment: .bottom) {
                        Text(settings.language.isArabic
                             ? "اضغط للتخطي"
                             : "Tap to skip")
                            .font(.footnote)
                            .foregroundStyle(Theme.brand)
                            .padding(.bottom, 32)
                    }
                    .contentShape(Rectangle())
                    .onTapGesture {
                        root.skipSplash()
                    }
                    .accessibilityAddTraits(.isButton)
                    .accessibilityAction {
                        root.skipSplash()
                    }
                    .transition(.opacity)
            } else {
                ZStack {
                    screen
                        .accessibilityHidden(queue.isAskingIfStillHere)
                    if queue.isAskingIfStillHere {
                        StillHereView()
                    }
                }
                .safeAreaInset(edge: .top, spacing: 0) { callAwareTopBar }
                .accessibilityHidden(root.guide.step != nil)
            }
            if root.isShowingSaved {
                SavedToast()
                    .transition(.opacity)
            }
            if !root.isShowingSplash && settings.hasSeenWelcome && !hasSeenOnboarding {
                OnboardingView { hasSeenOnboarding = true }
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.4), value: root.isShowingSplash)
        .animation(.easeInOut(duration: 0.4), value: root.guide.step == nil)
        .animation(.easeInOut(duration: 0.3), value: root.isShowingSaved)
        .animation(.easeInOut(duration: 0.4), value: settings.hasSeenWelcome)
        .animation(.easeInOut(duration: 0.4), value: hasSeenOnboarding)
        .animation(.easeInOut(duration: 0.4), value: queue.phase)
        .fullScreenCover(item: $root.page) { page in
            Group {
                switch page {
                case .settings: SettingsView(isStorageTemporary: isStorageTemporary)
                case .phrases: PhrasesView()
                }
            }
            .appPreferences()
        }
        .alert(
            Text(queue.problem?.title ?? "Can't listen right now"),
            isPresented: Binding(
                get: { queue.problem != nil },
                set: { if !$0 { queue.problem = nil } }
            ),
            presenting: queue.problem
        ) { problem in
            if problem.needsSettings {
                Button("Open Settings") {
                    if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                }
                Button("Cancel", role: .cancel) {}
            } else {
                Button("OK", role: .cancel) {}
            }
        } message: { problem in
            Text(problem.message)
        }
        .appPreferences()
        .task { await root.finishSplash() }
        .onChange(of: settings.language, initial: true) { _, language in
            language.applyToTextFields()
        }
        .onChange(of: settings.appearance, initial: true) { _, appearance in
            appearance.apply()
        }
        .onChange(of: scenePhase, initial: true) { _, phase in
            queue.isAppActive = phase == .active
            if phase == .active { settings.appearance.apply() }
        }
        .onChange(of: queue.phase) { _, phase in
            if phase != .called { showsCallConfirmation = false }
            if phase == .heard { root.showQueue() }
        }
        .onChange(of: queue.isAskingIfStillHere) { _, isAsking in
            if isAsking { root.showQueue() }
        }
    }

    private var callAwareTopBar: some View {
        TopBar()
            .frame(maxWidth: .infinity, alignment: .trailing)
            .overlay(alignment: .leading) {
                if queue.phase == .called && showsCallConfirmation && !queue.isAskingIfStillHere {
                    Button {
                        showsCallConfirmation = false
                    } label: {
                        Image(systemName: "chevron.backward")
                            .font(.system(size: 22, weight: .semibold))
                            .foregroundStyle(Theme.brand)
                            .frame(width: 48, height: 48)
                            .background(Theme.card, in: Circle())
                            .shadow(color: .black.opacity(0.12), radius: 8, y: 4)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text(verbatim: settings.language.isArabic
                        ? "الرجوع للتذكرة" : "Back to ticket"))
                    .padding(.horizontal, 20)
                }
            }
    }

    @ViewBuilder
    private var screen: some View {
        if !settings.hasSeenWelcome {
            WelcomeView()
        } else {
            switch queue.phase {
            case .starting where queue.isRetrying, .listening, .paused, .heard: WaitingView()
            case .idle, .starting: ReadyView()
            case .called: CalledView(showsConfirmation: $showsCallConfirmation)
            }
        }
    }
}

/// Confirms for a moment that Settings were saved.
private struct SavedToast: View {
    init() {}

    var body: some View {
        VStack {
            Text("Settings saved")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Theme.onSoftFill)
                .padding(.horizontal, 22)
                .padding(.vertical, 12)
                .background(Theme.toast, in: Capsule())
                .shadow(color: .black.opacity(0.12), radius: 8, y: 4)
            Spacer()
        }
        .padding(.top, 70)
        .allowsHitTesting(false)
    }
}
