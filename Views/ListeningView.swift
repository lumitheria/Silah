import SwiftUI

/// الشاشة الثانية: يسمع عن نورة (نفس تصميم Sketch)
struct ListeningView: View {
    @State private var viewModel: ListeningViewModel
    @Environment(\.dismiss) private var dismiss

    init(target: String) {
        _viewModel = State(initialValue: ListeningViewModel(target: target))
    }

    var body: some View {
        ZStack {
            Color.silaBackground.ignoresSafeArea()

            VStack(spacing: 0) {
                Spacer()

                // 🎤 زر المايك: يوقف ويكمّل
                PulsingMicButton(isListening: viewModel.isListening,
                                 action: viewModel.toggle)

                Spacer()

                // ✱ الملاحظة: تتغير حسب الحالة
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Image(systemName: "asterisk")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(Color(hex: 0xD9A76C))
                    Text(viewModel.isListening
                         ? "لا تراقب، إحنا نسمع عنك وننبهك بالفلاش أو الاهتزاز أول ما ينادون اسمك"
                         : "الاستماع متوقف، ما راح ننبهك. اضغط المايك عشان نكمّل")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.bottom, 8)

                // ⏸️ يسمع: يوقف بس — 🏠 واقف: يرجع للرئيسية
                SoftButton(title: viewModel.isListening ? "إيقاف الاستماع" : "رجوع للرئيسية") {
                    if viewModel.isListening {
                        viewModel.pause()
                    } else {
                        dismiss()
                    }
                }

                // ⚙️ شريط الأدوات على اليسار
                HStack {
                    Spacer()
                    BottomToolbar()
                }
                .padding(.top, 18)
            }
            .padding(.horizontal, 56)
            .padding(.bottom, 8)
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
