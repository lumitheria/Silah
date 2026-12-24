import SwiftUI

struct HomeView: View {
    @State private var viewModel = HomeViewModel()

    var body: some View {
        ZStack {
            Color.silaBackground.ignoresSafeArea()

            VStack(spacing: 16) {
                Spacer(minLength: 24)
                MicButton(action: viewModel.start, isEnabled: viewModel.canStart)
                Text("ابدأ الاستماع")
                    .font(.title2)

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
                .font(.title3)
            WaitTypePicker(selection: $viewModel.waitType)

            if viewModel.waitType == .name {
                NameSection(viewModel: viewModel)
            } else {
                NumberSection(number: $viewModel.numberInput)
            }

            PrimaryButton(title: "ابدأ", isEnabled: viewModel.canStart, action: viewModel.start)

            BottomToolbar()
        }
        .padding(24)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.white, in: UnevenRoundedRectangle(topLeadingRadius: 20, topTrailingRadius: 20))
        .ignoresSafeArea(edges: .bottom)
    }
}

/// قسم الاسم: زر الاسم السريع + قائمة الأسماء المحفوظة + خانة الكتابة
private struct NameSection: View {
    @Bindable var viewModel: HomeViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("الاسم").font(.title3)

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

private struct NumberSection: View {
    @Binding var number: String

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("رقم الدور").font(.title3)
            SilaTextField(placeholder: "اكتب الرقم", text: $number)
                .keyboardType(.numberPad)
        }
    }
}

/// مكان مؤقت لشاشة الاستماع — بنبنيها بعدين
struct ListeningView: View {
    let target: String
    var body: some View {
        Text("نسمع: \(target)")
            .font(.largeTitle.bold())
    }
}

#Preview {
    NavigationStack { HomeView() }
        .environment(\.layoutDirection, .rightToLeft)
}
