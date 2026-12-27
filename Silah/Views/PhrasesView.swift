import SwiftData
import SwiftUI

/// Tap a card to show it in large text to the people around you. Based on the team's cards design.
struct PhrasesView: View {
    @Environment(RootViewModel.self) private var root
    @Environment(AppSettings.self) private var settings
    @Environment(QueueViewModel.self) private var queue
    @Environment(\.modelContext) private var context
    @Environment(\.dynamicTypeSize) private var typeSize
    @Query(sort: \Phrase.createdAt) private var phrases: [Phrase]
    @State private var viewModel = PhrasesViewModel()

    init() {}

    private var columns: [GridItem] {
        Array(repeating: GridItem(.flexible(), spacing: 36), count: typeSize.isAccessibilitySize ? 1 : 2)
    }

    var body: some View {
        VStack(spacing: 0) {
            toolbar.padding(.top, 9)
            VStack(alignment: .leading, spacing: 8) {
                Text("Communication cards")
                    .font(.title.bold())
                    .foregroundStyle(Theme.text)
                    .accessibilityAddTraits(.isHeader)
                Text("Tap a phrase to show it in large text to the people around you")
                    .font(.subheadline)
                    .foregroundStyle(Theme.secondaryText)
                    .minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 20)
            .padding(.top, 10)
            ScrollViewReader { proxy in
                ScrollView {
                    grid
                        .padding(.horizontal, 20)
                        .padding(.top, 18)
                        .padding(.bottom, 20)
                }
                .onChange(of: phrases.count) { oldCount, newCount in
                    guard newCount > oldCount, let last = phrases.last else { return }
                    Task {
                        // Wait for the sheet to close, then show the new card.
                        try? await Task.sleep(for: .milliseconds(400))
                        withAnimation { proxy.scrollTo(last.persistentModelID, anchor: .bottom) }
                    }
                }
            }
            addButton
        }
        .background { PageBackground() }
        .sheet(item: $viewModel.sheet, onDismiss: { queue.stopSpeaking() }) { sheet in
            Group {
                switch sheet {
                case let .card(card): CardDetailSheet(card: card)
                case .chat: CardDetailSheet(card: nil)
                case .newCard: NewCardSheet { viewModel.add($0, to: context) }
                }
            }
            .appPreferences()
        }
    }

    private var toolbar: some View {
        HStack {
            BarButton(title: "Back", symbol: "chevron.backward") { root.page = nil }
                .glass(in: Circle())
            Spacer()
            HStack(spacing: 8) {
                BarButton(title: "Conversation", symbol: "bubble.left.and.text.bubble.right.fill") {
                    viewModel.sheet = .chat
                }
                BarButton(title: "Settings", symbol: "gearshape.fill") { root.page = .settings }
            }
            .barBackground()
        }
        .padding(.horizontal, 20)
    }

    private var grid: some View {
        LazyVGrid(columns: columns, spacing: 40) {
            ForEach(BuiltInPhrase.all) { phrase in
                let card = viewModel.card(for: phrase, language: settings.language)
                Button { viewModel.sheet = .card(card) } label: {
                    CardFace(symbol: card.symbol, title: card.title)
                }
                .buttonStyle(CardButtonStyle())
            }
            ForEach(phrases) { phrase in
                Button { viewModel.sheet = .card(viewModel.card(for: phrase)) } label: {
                    CardFace(symbol: "text.bubble", title: phrase.text)
                }
                .buttonStyle(CardButtonStyle())
                .id(phrase.persistentModelID)
                .contextMenu {
                    Button("Delete", systemImage: "trash", role: .destructive) {
                        viewModel.delete(phrase, from: context)
                    }
                }
                .accessibilityAction(named: Text("Delete")) { viewModel.delete(phrase, from: context) }
            }
        }
    }

    private var addButton: some View {
        VStack(spacing: 8) {
            Button { viewModel.sheet = .newCard } label: {
                Image(systemName: "plus")
                    .font(.system(size: 30))
                    .foregroundStyle(Theme.onSoftFill)
                    .frame(width: 56, height: 56)
                    .background(Theme.softFill, in: Circle())
            }
            .accessibilityLabel(Text("Add a card"))
            if !phrases.isEmpty {
                Text("Touch and hold a card you added to delete it.")
                    .font(.footnote)
                    .foregroundStyle(Theme.secondaryText)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
    }
}

/// The front of a card: its symbol in the corner and its title below.
private struct CardFace: View {
    var symbol: String
    var title: String
    @Environment(\.dynamicTypeSize) private var typeSize

    init(symbol: String, title: String) {
        self.symbol = symbol
        self.title = title
    }

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: symbol)
                .resizable()
                .scaledToFit()
                .foregroundStyle(Theme.brand)
                .frame(maxWidth: 46, maxHeight: symbol == "plus" ? 28 : 36, alignment: .leading)
                .frame(height: 36)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 19)
                .accessibilityHidden(true)
            Text(verbatim: title)
                .font(.subheadline.bold())
                .foregroundStyle(Theme.text)
                .multilineTextAlignment(.center)
                .minimumScaleFactor(0.6)
                .padding(.horizontal, 8)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
        .padding(.top, 18)
        .padding(.bottom, 8)
        .frame(maxWidth: .infinity)
        // The card keeps its size; only its text grows, unless the iPhone uses accessibility sizes.
        .frame(height: typeSize.isAccessibilitySize ? nil : 132)
    }
}

private struct CardButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: 19)
        configuration.label
            .background {
                shape.fill(configuration.isPressed ? Theme.softFillPressed : Theme.tile)
                    .shadow(color: Theme.nightTop.opacity(0.2), radius: 8, y: 4)
            }
            .contentShape(shape)
    }
}

/// The card in large text. The other person can answer by typing, and it becomes a conversation.
private struct CardDetailSheet: View {
    var card: PhrasesViewModel.Card?
    @Environment(QueueViewModel.self) private var queue
    @Environment(\.dismiss) private var dismiss
    @State private var viewModel: ChatViewModel
    @FocusState private var isTyping: Bool

    init(card: PhrasesViewModel.Card?) {
        self.card = card
        _viewModel = State(initialValue: ChatViewModel(card: card))
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Spacer()
                CloseButton { dismiss() }
            }
            .padding(.horizontal, 24)
            .padding(.top, 24)
            if let card, !viewModel.isChatting {
                phrase(card)
                actions(card)
            } else {
                conversation
                composer
            }
        }
        // The conversation opens at the same height as a card. The keyboard waits for a tap.
        .presentationDetents([.height(464)])
        .presentationCornerRadius(32)
        .presentationBackground(Theme.card)
    }

    private func phrase(_ card: PhrasesViewModel.Card) -> some View {
        FittingPage {
            Spacer(minLength: 0)
            Text(verbatim: card.detail)
                .font(.largeTitle.bold())
                .minimumScaleFactor(0.6)
            if !card.translation.isEmpty {
                Text(verbatim: card.translation)
                    .font(.title3.bold())
                    .padding(.top, 24)
            }
            Spacer(minLength: 0)
        }
        .foregroundStyle(Theme.text)
        .multilineTextAlignment(.center)
        .padding(.horizontal, 24)
    }

    private func actions(_ card: PhrasesViewModel.Card) -> some View {
        HStack {
            roundButton("Conversation", symbol: "bubble.left.and.text.bubble.right.fill") {
                queue.stopSpeaking()
                viewModel.beginChat()
            }
            Spacer()
            roundButton("Say it aloud", symbol: queue.isSpeaking ? "speaker.wave.3.fill" : "speaker.wave.2.fill") {
                queue.speak(card.detail)
            }
        }
        .padding(.horizontal, 32)
        .padding(.bottom, 24)
    }

    private func roundButton(
        _ title: LocalizedStringKey, symbol: String, action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 22))
                .foregroundStyle(Theme.onSoftFill)
                .frame(width: 56, height: 56)
                .background(Theme.softFill, in: Circle())
        }
        .accessibilityLabel(Text(title))
    }

    private var conversation: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: 12) {
                    ForEach(viewModel.messages) { message in
                        ChatBubble(message: message).id(message.id)
                    }
                }
                .padding(16)
            }
            .onChange(of: viewModel.messages.count) {
                if let last = viewModel.messages.last { proxy.scrollTo(last.id, anchor: .bottom) }
            }
        }
    }

    private var composer: some View {
        @Bindable var viewModel = viewModel
        return VStack(spacing: 14) {
            HStack(spacing: 12) {
                writerButton("My message", isReply: false)
                writerButton("Their reply", isReply: true)
            }
            HStack(spacing: 8) {
                AppTextField(title: "Message", prompt: viewModel.isReply ? "Please write your reply here" : "Write your own phrase",
                             text: $viewModel.draft)
                    .focused($isTyping)
                    .submitLabel(.send)
                    .onSubmit(send)
                Button(action: send) {
                    Image(systemName: "arrow.up.circle.fill")
                        .font(.system(size: 36))
                        .foregroundStyle(Theme.brand)
                        .frame(width: 44, height: 44)
                }
                .disabled(!viewModel.canSend)
                .opacity(viewModel.canSend ? 1 : 0.5)
                .accessibilityLabel(Text("Send"))
            }
        }
        .padding(16)
    }

    private func writerButton(_ title: LocalizedStringKey, isReply: Bool) -> some View {
        Button { viewModel.isReply = isReply } label: {
            Text(title)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .padding(.horizontal, 6)
                .frame(maxWidth: .infinity, minHeight: 44)
        }
        .buttonStyle(TileButtonStyle(isSelected: viewModel.isReply == isReply))
    }

    private func send() {
        viewModel.send()
        isTyping = true
    }
}

private struct ChatBubble: View {
    var message: ConversationMessage

    init(message: ConversationMessage) {
        self.message = message
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(message.isReply ? "Service provider" : "Me")
                .font(.footnote)
                .foregroundStyle(Theme.secondaryText)
            Text(verbatim: message.text)
                .font(.title2.weight(.semibold))
                .foregroundStyle(message.isReply ? Theme.onLavender : Theme.paper)
                .padding(16)
                .background(message.isReply ? Theme.lavender : Theme.strongFill,
                            in: RoundedRectangle(cornerRadius: 16))
        }
        .frame(maxWidth: .infinity, alignment: message.isReply ? .trailing : .leading)
        .accessibilityElement(children: .combine)
    }
}

/// Shows the new card while it is being written.
private struct NewCardSheet: View {
    var onAdd: (String) -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(AppSettings.self) private var settings
    @State private var text = ""
    @FocusState private var isTyping: Bool

    init(onAdd: @escaping (String) -> Void) {
        self.onAdd = onAdd
    }

    private var trimmed: String { text.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        FittingPage {
            CardFace(symbol: "text.bubble", title: trimmed.isEmpty ? settings.language.string("Your phrase") : trimmed)
                .background {
                    RoundedRectangle(cornerRadius: 19).fill(Theme.tile)
                        .shadow(color: Theme.nightTop.opacity(0.2), radius: 8, y: 4)
                }
                .frame(width: 170)
                .padding(.top, 24)
            AppTextField(title: "Your phrase", prompt: "Write your own phrase", text: $text)
                .focused($isTyping)
                .padding(.top, 24)
            Button("Confirm") {
                onAdd(trimmed)
                dismiss()
            }
            .buttonStyle(.app(.strong))
            .frame(maxWidth: 160)
            .disabled(trimmed.isEmpty)
            .padding(.vertical, 16)
        }
        .padding(.horizontal, 24)
        .presentationDetents([.height(330)])
        .presentationCornerRadius(32)
        .presentationBackground(Theme.card)
        .onAppear { isTyping = true }
    }
}
