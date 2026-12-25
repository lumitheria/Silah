import SwiftUI

/// الشاشة الرئيسية: نفس تصميم Sketch
struct HomeView: View {
    @State private var viewModel = HomeViewModel()

    var body: some View {
        ZStack {
            Color.silaBackground.ignoresSafeArea()

            VStack(spacing: 16) {
                Spacer(minLength: 24)

                // 🎤 المايك + العنوان
                MicButton()
                Text("ابدأ الاستماع")
                    .font(.title)

                Spacer(minLength: 16)

                // الكرت الأبيض
                WaitCard(viewModel: viewModel)
            }
        }
        .navigationDestination(isPresented: $viewModel.goToListening) {
            ListeningView(target: viewModel.target)
        }
    }
}

/// الكرت الأبيض اللي تحت
private struct WaitCard: View {
    @Bindable var viewModel: HomeViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text("نوع الانتظار؟")
                .font(.title2)

            WaitTypePicker(selection: $viewModel.waitType)

            if viewModel.waitType == .name {
                NameSection(viewModel: viewModel)
            } else {
                // حالة الرقم: خانة بس، بدون عنوان
                SilaTextField(placeholder: "اكتب الرقم", text: $viewModel.numberInput)
                    .keyboardType(.numberPad)
            }

            PrimaryButton(title: "ابدأ", isEnabled: viewModel.canStart, action: viewModel.start)

            // ⚙️ شريط الأدوات على اليسار
            HStack {
                Spacer()
                BottomToolbar()
            }
        }
        .padding(24)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            UnevenRoundedRectangle(topLeadingRadius: 20, topTrailingRadius: 20)
                .fill(.white)
                .shadow(color: .black.opacity(0.06), radius: 12, x: 0, y: -2)
                .ignoresSafeArea(edges: .bottom)
        )
        .padding(.horizontal, 24)   // المسافة عن أطراف الشاشة
    }
}

/// قسم الاسم: العنوان + الاسم السريع + الأسماء المسجلة + خانة الكتابة
private struct NameSection: View {
    @Bindable var viewModel: HomeViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("الاسم")
                .font(.title2)

            HStack(spacing: 12) {
                if let quick = viewModel.quickName {
                    SavedNameChip(name: quick) { viewModel.select(quick) }
                }
                if !viewModel.savedNames.isEmpty {
                    SavedNamesMenu(names: viewModel.savedNames,
                                   onSelect: viewModel.select,
                                   onDelete: viewModel.delete)
                }
            }

            SilaTextField(placeholder: "اكتب اسمك", text: $viewModel.nameInput)
        }
    }
}

#Preview {
    NavigationStack { HomeView() }
        .environment(\.layoutDirection, .rightToLeft)
}
