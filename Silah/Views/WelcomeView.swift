import SwiftUI

struct WelcomeView: View {
    @Environment(AppSettings.self) private var settings
    @State private var viewModel = WelcomeViewModel()
    @FocusState private var isTyping: Bool

    var body: some View {
        FittingPage {
            Spacer(minLength: 16)
            if !isTyping {
                EarLogo()
                    .frame(maxWidth: 210)
                    .padding(.bottom, 12)
            }
            VStack(spacing: 12) {
                Text("Welcome")
                    .font(.largeTitle.bold())
                    .foregroundStyle(Theme.text)
                    .accessibilityAddTraits(.isHeader)
                Text("We listen for the call on your behalf and alert you when your name is called.")
                    .font(.body)
                    .foregroundStyle(Theme.secondaryText)
            }
            .multilineTextAlignment(.center)
            .padding(.horizontal, 40)
            Spacer(minLength: 24)
            BottomPanel {
                AppTextField(title: "Your name", prompt: "Write your name", text: $viewModel.name)
                    .textContentType(.givenName)
                    .submitLabel(.done)
                    .focused($isTyping)
                Note(text: "We use it to know when you're called, and save it for next time.")
                Button("Start") { viewModel.finish(settings: settings) }
                    .buttonStyle(.app(.strong))
            }
        }
    }
}
