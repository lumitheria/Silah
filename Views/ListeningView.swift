import SwiftUI

/// الشاشة الثانية: يسمع عن نورة
struct ListeningView: View {
    @State private var viewModel: ListeningViewModel
    @Environment(\.dismiss) private var dismiss

    init(target: String) {
        _viewModel = State(initialValue: ListeningViewModel(target: target))
    }

    var body: some View {
        ZStack {
            Color.silaBackground.ignoresSafeArea()

            VStack(spacing: 20) {
                Spacer()

                PulsingMicButton(isListening: viewModel.isListening,
                                 action: viewModel.toggle)

                Text(viewModel.isListening ? "نسمع: \(viewModel.target)" : "الاستماع متوقف")
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(Color.silaPrimary)

                Spacer()

                HStack(alignment: .top, spacing: 6) {
                    Image(systemName: "asterisk")
                        .font(.caption)
                        .foregroundStyle(Color(hex: 0xEF9D7F))
                    Text("لا تراقب، إحنا نسمع عنك وننبهك بالفلاش والاهتزاز أول ما ينادون \(viewModel.target)")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 24)

                SoftButton(title: "إيقاف الاستماع") {
                    viewModel.stop()
                    dismiss()
                }
                .padding(.horizontal, 24)

                HStack {
                    BottomToolbar()
                    Spacer()
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 8)
            }
        }
        .navigationBarBackButtonHidden(true)
        .onAppear { viewModel.start() }
        .onDisappear { viewModel.stop() }
    }
}

#Preview {
    NavigationStack { ListeningView(target: "حنين") }
        .environment(\.layoutDirection, .rightToLeft)
}
