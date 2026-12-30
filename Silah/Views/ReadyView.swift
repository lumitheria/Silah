import SwiftData
import SwiftUI

struct ReadyView: View {
    private enum Field { case name }

    @Environment(QueueViewModel.self) private var queue
    @Environment(RootViewModel.self) private var root
    @Environment(AppSettings.self) private var settings
    @Environment(\.modelContext) private var context
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Query(sort: \SavedName.createdAt, order: .reverse) private var savedNames: [SavedName]
    @State private var viewModel = ReadyViewModel()
    @State private var showNumberPad = false
    @FocusState private var focusedField: Field?

    init() {}

    private var names: [String] {
        viewModel.names(own: settings.name, saved: savedNames.map(\.text))
    }

    var body: some View {
        FittingPage {
            if !viewModel.isSettingUp {
                Text("Are you ready?")
                    .font(.largeTitle.weight(.semibold))
                    .foregroundStyle(Theme.text)
                    .accessibilityAddTraits(.isHeader)
                    // The right side in Arabic and the left side in English.
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 24)
                    .padding(.top, 28)
            }
            Spacer(minLength: 12)
            // The names need the room above the keyboard while they are showing.
            if !isShowingSuggestions {
                micButton
            }
            Spacer(minLength: 12)
            if viewModel.isSettingUp {
                setupPanel
                    .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(reduceMotion ? nil : .spring(duration: 0.4), value: focusedField)
        .animation(reduceMotion ? nil : .spring(duration: 0.4), value: isShowingSuggestions)
        .animation(reduceMotion ? nil : .spring(duration: 0.4), value: showNumberPad)
        .task {
            // Let the page settle first, so the light lands on the buttons.
            try? await Task.sleep(for: .milliseconds(600))
            guard !Task.isCancelled, queue.phase == .idle, root.page == nil else { return }
            root.guide.begin(settings: settings)
        }
        .onChange(of: root.guide.step) { _, step in
            withAnimation(reduceMotion ? nil : .spring(duration: 0.5)) {
                if step?.needsPanel ?? false {
                    viewModel.open(ownName: settings.name)
                } else {
                    viewModel.isSettingUp = false
                }
            }
        }
        .onChange(of: viewModel.waitType) { _, type in
            showNumberPad = false
            if type == .number { focusedField = nil }
        }
        .onChange(of: viewModel.isSettingUp) { _, isSettingUp in
            if !isSettingUp { showNumberPad = false }
        }
        .onDisappear {
            showNumberPad = false
        }
        .alert("Edit name", isPresented: $viewModel.isEditingName) {
            TextField(settings.language.isArabic ? "الاسم الثلاثي" : "Full name", text: $viewModel.editedName)
            Button("Save") {
                viewModel.finishEditing(saved: savedNames, settings: settings, in: context)
            }
            .disabled(!WaitTarget.isFullName(viewModel.editedName))
            Button("Cancel", role: .cancel) {}
        }
    }

    private var suggestions: [String] {
        Array(viewModel.suggestions(from: names).prefix(4))
    }

    private var isShowingSuggestions: Bool {
        viewModel.isSettingUp && viewModel.waitType == .name && focusedField == .name && !suggestions.isEmpty
    }

    private var micDiameter: CGFloat {
        guard viewModel.isSettingUp else { return 240 }
        if viewModel.waitType == .number { return showNumberPad ? 100 : 200 }
        return focusedField == nil ? 200 : 120
    }

    private var micButton: some View {
        Button {
            focusedField = nil
            withAnimation(reduceMotion ? nil : .spring(duration: 0.5)) {
                if viewModel.isSettingUp {
                    viewModel.isSettingUp = false
                } else {
                    viewModel.open(ownName: settings.name)
                }
            }
        } label: {
            VStack(spacing: 16) {
                MicOrb(diameter: micDiameter)
                    .guideTarget(.microphone, in: root.guide)
                if viewModel.isSettingUp && focusedField == nil {
                    Text("Start listening")
                        .font(.title2)
                        .foregroundStyle(Theme.text)
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(viewModel.isSettingUp ? Text("Close") : Text("Start listening"))
    }

    private var setupPanel: some View {
        BottomPanel {
            Text("What are you waiting with?")
                .font(.title3.weight(.medium))
                .foregroundStyle(Theme.text)
                .accessibilityAddTraits(.isHeader)
            ChoiceRow(options: WaitType.allCases, selection: $viewModel.waitType) { type in
                switch type {
                case .name: Text("Name")
                case .number: Text("Queue number")
                }
            }
            .guideTarget(.waitType, in: root.guide)
            switch viewModel.waitType {
            case .number:
                queueNumberPad
                    .guideTarget(.field, in: root.guide)
            case .name:
                AppTextField(
                    title: settings.language.isArabic ? "الاسم الثلاثي" : "Full name",
                    prompt: settings.language.isArabic ? "الاسم الأول، اسم الأب، اسم العائلة" : "First, middle, and family name",
                    text: $viewModel.typedName
                )
                    .textContentType(.name)
                    .submitLabel(.done)
                    .focused($focusedField, equals: .name)
                    .guideTarget(.field, in: root.guide)
                if isShowingSuggestions {
                    suggestionList
                } else if !viewModel.typedName.isEmpty && !WaitTarget.isFullName(viewModel.typedName) {
                    Text(verbatim: settings.language.isArabic
                         ? "أدخل الاسم الثلاثي للتحقق من دورك."
                         : "Enter your full name to verify your turn.")
                        .font(.footnote)
                        .foregroundStyle(Theme.secondaryText)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            Button(action: start) {
                if queue.phase == .starting { Text("Getting ready…") } else { Text("Start") }
            }
            .buttonStyle(.app(.strong))
            .disabled(queue.phase != .idle || viewModel.target == nil)
            .guideTarget(.start, in: root.guide)
        }
    }

    // The queue number uses an in-app keypad, so no system keyboard appears.
    private var queueNumberPad: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(verbatim: settings.language.isArabic ? "رقم الدور" : "Queue number")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Theme.text)

            Button {
                focusedField = nil
                showNumberPad.toggle()
            } label: {
                Text(verbatim: viewModel.number.isEmpty
                     ? (settings.language.isArabic ? "أدخل رقم الدور" : "Enter queue number")
                     : viewModel.number)
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(viewModel.number.isEmpty ? Theme.secondaryText : Theme.text)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .frame(maxWidth: .infinity, minHeight: 52)
                    .padding(.horizontal, 12)
                    .background(Theme.input, in: RoundedRectangle(cornerRadius: 14))
                    .overlay {
                        RoundedRectangle(cornerRadius: 14)
                            .strokeBorder(Theme.brand.opacity(showNumberPad ? 1 : 0.35),
                                          lineWidth: showNumberPad ? 2 : 1)
                    }
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text(verbatim: settings.language.isArabic ? "رقم الدور" : "Queue number"))
            .accessibilityValue(Text(verbatim: viewModel.number))
            .accessibilityHint(Text(verbatim: settings.language.isArabic
                                    ? (showNumberPad ? "إغلاق لوحة الأرقام" : "فتح لوحة الأرقام")
                                    : (showNumberPad ? "Hide number pad" : "Show number pad")))

            if showNumberPad {
                VStack(spacing: 8) {
                  

                    LazyVGrid(
                        columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 3),
                        spacing: 8
                    ) {
                        ForEach(["1", "2", "3", "4", "5", "6", "7", "8", "9", "clear", "0", "delete"], id: \.self) { key in
                            numberKey(key)
                        }
                    }
                    .environment(\.layoutDirection, .leftToRight)
                }
                .transition(reduceMotion ? .opacity : .opacity.combined(with: .move(edge: .bottom)))
            }
        }
    }

    private func numberKey(_ key: String) -> some View {
        let isAction = key == "clear" || key == "delete"
        let label = key == "clear"
            ? (settings.language.isArabic ? "مسح الرقم" : "Clear number")
            : key == "delete"
            ? (settings.language.isArabic ? "حذف آخر رقم" : "Delete last digit")
            : key

        return Button {
            switch key {
            case "clear":
                viewModel.number = ""
            case "delete":
                if !viewModel.number.isEmpty { viewModel.number.removeLast() }
            default:
                viewModel.number.append(contentsOf: key)
            }
        } label: {
            Group {
                if key == "clear" {
                    Image(systemName: "trash")
                } else if key == "delete" {
                    Image(systemName: "delete.left")
                } else {
                    Text(verbatim: key)
                }
            }
            .font(.system(size: 20, weight: .semibold))
            .foregroundStyle(Theme.brand)
            .frame(maxWidth: .infinity, minHeight: 46)
            .background(Theme.softFill, in: RoundedRectangle(cornerRadius: 12))
            .overlay {
                RoundedRectangle(cornerRadius: 12)
                    .strokeBorder(Theme.brand.opacity(0.16), lineWidth: 1)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(isAction && viewModel.number.isEmpty)
        .opacity(isAction && viewModel.number.isEmpty ? 0.45 : 1)
        .accessibilityLabel(Text(verbatim: label))
    }

    /// Names used before drop down under the field while typing. Each can be edited or deleted.
    private var suggestionList: some View {
        VStack(spacing: 0) {
            ForEach(suggestions, id: \.self) { name in
                HStack(spacing: 0) {
                    Button {
                        viewModel.typedName = name
                        focusedField = nil
                    } label: {
                        Label {
                            Text(verbatim: name).foregroundStyle(Theme.text)
                        } icon: {
                            Image(systemName: "clock.arrow.circlepath")
                                .font(.system(size: 16))
                                .foregroundStyle(Theme.brand)
                        }
                        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                        .contentShape(Rectangle())
                    }
                    rowButton("Edit", symbol: "pencil", name: name) { viewModel.beginEditing(name) }
                    rowButton("Delete", symbol: "trash", name: name) {
                        withAnimation(reduceMotion ? nil : .default) {
                            viewModel.delete(name, saved: savedNames, settings: settings, in: context)
                        }
                    }
                }
            }
        }
        .buttonStyle(.plain)
        .padding(.leading, 14)
        .background(Theme.input, in: RoundedRectangle(cornerRadius: 10))
    }

    private func rowButton(
        _ title: LocalizedStringKey, symbol: String, name: String, action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 16))
                .foregroundStyle(Theme.brand)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .accessibilityLabel(Text(title))
        .accessibilityValue(Text(verbatim: name))
    }

    private func start() {
        guard let target = viewModel.target else { return }
        showNumberPad = false
        focusedField = nil
        viewModel.remember(target, names: names, in: context)
        queue.start(target)
    }
}
