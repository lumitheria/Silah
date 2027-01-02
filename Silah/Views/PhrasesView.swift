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
    @Environment(AppSettings.self) private var settings
    @FocusState private var isTyping: Bool
    @State private var prefersSignKeyboard = false
    @State private var showsCardSigns = false
    @State private var detent: PresentationDetent = .height(464)

    private var usesSignKeyboard: Bool { !viewModel.isReply && prefersSignKeyboard }

    // This is a transient preview of the draft, not another conversation message.
    private var showsDraftPreview: Bool {
        usesSignKeyboard && viewModel.canSend
    }

    private func label(_ arabic: String, _ english: String) -> String {
        settings.language.isArabic ? arabic : english
    }

    private func arabicText(for card: PhrasesViewModel.Card) -> String? {
        if SignAlphabet.hasArabicLetters(in: card.detail) { return card.detail }
        if SignAlphabet.hasArabicLetters(in: card.translation) { return card.translation }
        return nil
    }

    init(card: PhrasesViewModel.Card?) {
        self.card = card
        _viewModel = State(initialValue: ChatViewModel(card: card))
    }
    

    var body: some View {
        VStack(spacing: 0) {
          
            if let card, !viewModel.isChatting {
                phrase(card)
                actions(card)
            } else {
                // The preview occupies the dedicated area above the controls.
                // Keep the conversation alive behind it so its messages and
                // scroll position are preserved when the draft is sent.
                ZStack {
                    conversation
                        .opacity(showsDraftPreview ? 0 : 1)
                        .allowsHitTesting(!showsDraftPreview)
                        .accessibilityHidden(showsDraftPreview)

                    if showsDraftPreview {
                        SignDraftPreview(text: viewModel.draft)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 8)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                composer
            }
        }
        // Keep the original height, with room to expand for the sign keyboard.
        .presentationDetents([.height(464), .large], selection: $detent)
        .onChange(of: usesSignKeyboard) { _, active in
            if active {
                isTyping = false
                detent = .large
            }
        }
        .presentationCornerRadius(32)
        .presentationBackground(Theme.card)
    }

    private func phrase(_ card: PhrasesViewModel.Card) -> some View {
        let videos = SignVideos.names(for: card.symbol)
        return FittingPage {
            if !videos.isEmpty {
                SignVideoView(names: videos)
                    .aspectRatio(16 / 9, contentMode: .fit)
                    .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                    .padding(.top, 24)
                    .accessibilityLabel(Text(verbatim: settings.language.isArabic
                        ? "العبارة بلغة الإشارة" : "Phrase in sign language"))
                Text(verbatim: settings.language.isArabic
                     ? " قاموس لغة الإشارة السعودية"
                     : "Saudi Sign Language Dictionary")
                    .font(.caption2)
                    .foregroundStyle(Theme.secondaryText)
                    .padding(.top, 6)
            }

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
                    Color.clear
                        .frame(height: 1)
                        .id("conversation-bottom")
                        .accessibilityHidden(true)
                }
                .padding(16)
            }
            .onChange(of: viewModel.messages.count) {
                proxy.scrollTo("conversation-bottom", anchor: .bottom)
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
            if !viewModel.isReply {
                Button {
                    isTyping = false
                    prefersSignKeyboard.toggle()
                    if !prefersSignKeyboard { isTyping = true }
                } label: {
                    HStack {
                        Image(systemName: usesSignKeyboard ? "keyboard" : "hand.raised")
                        Text(verbatim: usesSignKeyboard
                             ? label("الكيبورد العادي", "Text keyboard")
                             : label("الكيبورد الإشاري", "Sign keyboard"))
                        Spacer()
                    }
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(Theme.onSoftFill)
                    .padding(10)
                    .background(Theme.softFill, in: RoundedRectangle(cornerRadius: 12))
                }
                .buttonStyle(.plain)
            }
            HStack(spacing: 8) {
                if usesSignKeyboard {
                    SignDraftField(
                        text: viewModel.draft,
                        placeholder: label("اكتب باستخدام الإشارات", "Type using signs")
                    )
                } else {
                    AppTextField(title: "Message", prompt: viewModel.isReply ? "Please write your reply here" : "Write your own phrase",
                                 text: $viewModel.draft)
                        .focused($isTyping)
                        .submitLabel(.send)
                        .onSubmit(send)
                }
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
            if usesSignKeyboard {
                SignKeyboard(text: $viewModel.draft)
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
        guard viewModel.canSend else { return }
        let wasUsingSignKeyboard = usesSignKeyboard
        viewModel.send() // Preserve the existing turn-taking behavior.
        isTyping = !usesSignKeyboard && !wasUsingSignKeyboard
        if usesSignKeyboard { detent = .large }
    }
}

/// The dedicated, live fingerspelling panel. Large sign images are displayed
/// above their written letters, in right-to-left reading order.
private struct SignDraftPreview: View {
    let text: String
    @Environment(AppSettings.self) private var settings
    @Environment(\.dynamicTypeSize) private var typeSize

    private var columnCount: Int { typeSize.isAccessibilitySize ? 4 : 5 }

    /// Keep words together when possible. The common "لا" key is displayed
    /// as two existing sign images in one cell, not a fabricated hand sign.
    private func tiles(for word: String) -> [String] {
        let letters = SignAlphabet.characters(in: word)
        var result: [String] = []
        var index = 0
        while index < letters.count {
            if letters[index] == "ل", index + 1 < letters.count,
               letters[index + 1] == "ا" {
                result.append("لا")
                index += 2
            } else {
                result.append(String(letters[index]))
                index += 1
            }
        }
        return result
    }

    private var rows: [[String]] {
        var result: [[String]] = []
        var current: [String] = []
        for word in text.split(whereSeparator: { $0.isWhitespace }) {
            let wordTiles = tiles(for: String(word))
            guard !wordTiles.isEmpty else { continue }
            if !current.isEmpty {
                if current.count + 1 + wordTiles.count <= columnCount {
                    current.append("")
                } else {
                    result.append(current)
                    current = []
                }
            }
            for tile in wordTiles {
                current.append(tile)
                if current.count == columnCount {
                    result.append(current)
                    current = []
                }
            }
        }
        if !current.isEmpty { result.append(current) }
        return result.map { row in
            row + Array(repeating: "", count: columnCount - row.count)
        }
    }

    var body: some View {
        GeometryReader { geometry in
            let displayRows = rows
            let visibleRows = max(1, min(2, displayRows.count))
            let imageHeight = max(33, min(62, (geometry.size.height - 28) / CGFloat(visibleRows) - 24))
            ScrollViewReader { proxy in
                ScrollView(.vertical) {
                    VStack(spacing: 8) {
                        ForEach(Array(displayRows.enumerated()), id: \.offset) { row in
                            HStack(spacing: 5) {
                                ForEach(Array(row.element.enumerated()), id: \.offset) { tile in
                                    previewTile(tile.element, imageHeight: imageHeight)
                                }
                            }
                            .environment(\.layoutDirection, .rightToLeft)
                        }
                        Color.clear
                            .frame(height: 1)
                            .id("sign-preview-end")
                    }
                    .padding(12)
                    .frame(minHeight: geometry.size.height, alignment: .center)
                }
                .onChange(of: text) { _, _ in
                    // Only scroll the panel itself if a long draft overflows it.
                    proxy.scrollTo("sign-preview-end", anchor: .bottom)
                }
            }
        }
        .frame(maxWidth: .infinity)
        .background(Theme.softFill.opacity(0.32), in: RoundedRectangle(cornerRadius: 20))
        .overlay {
            RoundedRectangle(cornerRadius: 20)
                .strokeBorder(Theme.brand.opacity(0.28), lineWidth: 1.4)
        }
        .clipShape(RoundedRectangle(cornerRadius: 20))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: settings.language.isArabic
                                 ? "معاينة تهجئة الرسالة بالإشارات"
                                 : "Draft fingerspelling preview"))
        .accessibilityValue(Text(verbatim: text))
    }

    @ViewBuilder
    private func previewTile(_ tile: String, imageHeight: CGFloat) -> some View {
        if tile.isEmpty {
            Color.clear
                .frame(maxWidth: .infinity)
                .frame(height: imageHeight + 24)
                .accessibilityHidden(true)
        } else {
            let images = tile.compactMap { SignAlphabet.image(for: $0) }
            VStack(spacing: 4) {
                if images.count == tile.count {
                    HStack(spacing: 2) {
                        ForEach(Array(images.enumerated()), id: \.offset) { item in
                            Image(uiImage: item.element)
                                .resizable()
                                .scaledToFit()
                                .frame(maxWidth: .infinity, maxHeight: .infinity)
                        }
                    }
                    .frame(height: imageHeight)
                    .environment(\.layoutDirection, .rightToLeft)
                    Text(verbatim: tile)
                        .font(.subheadline.weight(.semibold))
                } else {
                    // Keep unillustrated letters readable as text.
                    Text(verbatim: tile)
                        .font(.title2.weight(.semibold))
                        .frame(height: imageHeight + 20)
                }
            }
            .foregroundStyle(Theme.text)
            .frame(maxWidth: .infinity)
            .frame(height: imageHeight + 24)
        }
    }
}

/// A custom display field: its caret blinks without bringing up the iOS keyboard.
/// The keyboard buttons continue to edit the same ChatViewModel.draft.
private struct SignDraftField: View {
    let text: String
    let placeholder: String
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 4) {
                    if text.isEmpty {
                        caret
                        Text(verbatim: placeholder)
                            .foregroundStyle(Theme.secondaryText)
                    } else {
                        Text(verbatim: text)
                            .foregroundStyle(Theme.text)
                        caret
                    }
                }
                .font(.body)
                .lineLimit(1)
                .fixedSize(horizontal: true, vertical: false)
                .frame(minHeight: 46)
                .padding(.horizontal, 12)
            }
            .onChange(of: text) { _, _ in
                proxy.scrollTo("sign-draft-caret")
            }
        }
        .frame(height: 48)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.tile, in: RoundedRectangle(cornerRadius: 12))
        .overlay {
            RoundedRectangle(cornerRadius: 12)
                .strokeBorder(Theme.brand.opacity(0.75), lineWidth: 1.4)
        }
        .environment(\.layoutDirection, .rightToLeft)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: placeholder))
        .accessibilityValue(Text(verbatim: text))
    }

    private var caret: some View {
        TimelineView(.periodic(from: .now, by: 0.5)) { context in
            let visible = reduceMotion || Int(context.date.timeIntervalSinceReferenceDate * 2) % 2 == 0
            RoundedRectangle(cornerRadius: 1)
                .fill(Theme.brand)
                .frame(width: 2, height: 23)
                .opacity(visible ? 1 : 0)
        }
        .id("sign-draft-caret")
        .accessibilityHidden(true)
    }
}

private struct ChatBubble: View {
    var message: ConversationMessage
    @Environment(AppSettings.self) private var settings
    @State private var showsSigns = true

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

            if message.isReply && SignAlphabet.hasArabicLetters(in: message.text) {
                Button {
                    showsSigns.toggle()
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "hand.raised")
                        Text(verbatim: settings.language.isArabic
                             ? (showsSigns ? "إخفاء الإشارات" : "عرض بالإشارة")
                             : (showsSigns ? "Hide signs" : "Show signs"))
                        Image(systemName: showsSigns ? "chevron.up" : "chevron.down")
                    }
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Theme.brand)
                }
                .buttonStyle(.plain)
                if showsSigns {
                    SignTextView(text: message.text)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: message.isReply ? .trailing : .leading)
        .accessibilityElement(children: .contain)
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
