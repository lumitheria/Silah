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
                AppTextField(
                    title: settings.language.isArabic ? "الاسم الثلاثي" : "Full name",
                    prompt: settings.language.isArabic ? "الاسم الأول، اسم الأب، اسم العائلة" : "First, middle, and family name",
                    text: $viewModel.name
                )
                    .textContentType(.name)
                    .submitLabel(.done)
                    .focused($isTyping)
                Note(text: settings.language.isArabic
                     ? "نستمع لاسمك الأول، ونستخدم الاسم الثلاثي للتحقق من دورك."
                     : "We listen for your first name and use your full name to verify your turn.")
                if !viewModel.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !viewModel.canFinish {
                    Text(verbatim: settings.language.isArabic
                         ? "اكتب اسمك الثلاثي للمتابعة."
                         : "Enter your first, middle, and family name to continue.")
                        .font(.footnote)
                        .foregroundStyle(Theme.secondaryText)
                }
                Button {
                    viewModel.finish(settings: settings)
                } label: {
                    Text(verbatim: viewModel.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                         ? (settings.language.isArabic ? "تخطي" : "Skip")
                         : (settings.language.isArabic ? "ابدأ" : "Start"))
                }
                .buttonStyle(.app(.strong))
                .disabled(!viewModel.canFinish)
            }
        }
    }
}
