import SwiftData
import SwiftUI

struct ReadyView: View {
    private enum Field { case number, name }

    @Environment(QueueViewModel.self) private var queue
    @Environment(RootViewModel.self) private var root
    @Environment(AppSettings.self) private var settings
    @Environment(\.modelContext) private var context
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Query(sort: \SavedName.createdAt, order: .reverse) private var savedNames: [SavedName]
    @State private var viewModel = ReadyViewModel()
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
        .alert("Edit name", isPresented: $viewModel.isEditingName) {
            TextField("Name", text: $viewModel.editedName)
            Button("Save") {
                viewModel.finishEditing(saved: savedNames, settings: settings, in: context)
            }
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
                AppTextField(title: "Queue number", prompt: "Write the number", text: $viewModel.number)
                    .keyboardType(.numbersAndPunctuation)
                    .submitLabel(.done)
                    .focused($focusedField, equals: .number)
                    .guideTarget(.field, in: root.guide)
            case .name:
                AppTextField(title: "Name", prompt: "Write a name", text: $viewModel.typedName)
                    .submitLabel(.done)
                    .focused($focusedField, equals: .name)
                    .guideTarget(.field, in: root.guide)
                if isShowingSuggestions { suggestionList }
            }
            Button(action: start) {
                if queue.phase == .starting { Text("Getting ready…") } else { Text("Start") }
            }
            .buttonStyle(.app(.strong))
            .disabled(queue.phase != .idle || viewModel.target == nil)
            .guideTarget(.start, in: root.guide)
        }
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
        focusedField = nil
        viewModel.remember(target, names: names, in: context)
        queue.start(target)
    }
}
