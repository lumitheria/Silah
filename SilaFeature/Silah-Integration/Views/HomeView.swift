import SwiftUI

struct HomeView: View {
    @State private var viewModel = HomeViewModel()
    @State private var showSettings = false
    var onOpenCards: (() -> Void)? = nil
    var onOpenConversation: ((SilaDetectedCall) -> Void)? = nil

    var body: some View {
        ZStack {
            Color.silaBackground.ignoresSafeArea()

            VStack(spacing: 16) {
                Spacer(minLength: 24)
                MicButton(action: viewModel.start, isEnabled: viewModel.canStart)
                Text("ابدأ الاستماع")
                    .font(.title2)

                WaitCard(viewModel: viewModel, onSettings: { showSettings = true }, onCards: onOpenCards)
            }
        }
        .onAppear { viewModel.refreshNames() }
        .sheet(isPresented: $showSettings, onDismiss: { viewModel.refreshNames() }) {
            ContentView()
        }
        .navigationDestination(isPresented: $viewModel.goToListening) {
            ListeningView(target: viewModel.target,
                          waitType: viewModel.waitType,
                          onOpenCards: onOpenCards,
                          onOpenConversation: onOpenConversation)
        }
    }
}

/// الكرت الأبيض اللي تحت
private struct WaitCard: View {
    @Bindable var viewModel: HomeViewModel
    let onSettings: () -> Void
    let onCards: (() -> Void)?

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

            BottomToolbar(onSettings: onSettings, onMessages: onCards)
        }
        .padding(24)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.white, in: UnevenRoundedRectangle(topLeadingRadius: 20, topTrailingRadius: 20))
        .ignoresSafeArea(edges: .bottom)
        .environment(\.colorScheme, .light)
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

