import SwiftUI

enum AppColor {
    static let background = Color(hex: 0xF5F4F2)
    static let beige = Color(hex: 0xEDD3B6)
    static let lavender = Color(hex: 0xD6D4E7)
    static let purple = Color(hex: 0x59448A)
    static let gray = Color(hex: 0x726E6E)
    static let card = Color(hex: 0xE9E5F5)
    static let field = Color(hex: 0xFDFDFD)
}

let cardIconSize: CGFloat = 36

func arabicFont(_ size: CGFloat) -> Font {
    .system(size: size, weight: .bold)
}

struct CommCard: Identifiable {
    let id = UUID()
    let icon: String
    let title: String
    let detail: String
    let english: String
}

struct CommunicationCardsView: View {
    @State private var cards: [CommCard] = [
        CommCard(icon: "hand.raised",
                 title: "أنا أصمّ، شكرًا لتفهمك",
                 detail: "أنا أصمّ، شكرًا لتفهمك",
                 english: "I am deaf. Thank you for understanding."),
        CommCard(icon: "timer",
                 title: "أخبرني عند حلول دوري",
                 detail: "أخبرني عندما يحين دوري من فضلك",
                 english: "Please let me know when it's my turn."),
        CommCard(icon: "figure.stand.dress.line.vertical.figure",
                 title: "أين دورة المياه؟",
                 detail: "أين دورة المياه؟",
                 english: "Where is the bathroom?"),
        CommCard(icon: "plus",
                 title: "أحتاج مساعدة",
                 detail: "أحتاج مساعدة",
                 english: "I need help."),
        CommCard(icon: "arrow.left.and.right.circle",
                 title: "هل يمكنك إفساح مكان؟",
                 detail: "هل يمكنك إفساح مكان؟",
                 english: "Could you make some space?"),
        CommCard(icon: "heart",
                 title: "جزاك الله خيرًا",
                 detail: "جزاك الله خيرًا",
                 english: "Thank you")
    ]

    @Environment(\.dismiss) private var dismiss
    @State private var selectedCard: CommCard?
    @State private var showChat = false
    @State private var showAddCard = false

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 36), count: 2)

    var body: some View {
        ZStack {
            AppColor.background.ignoresSafeArea()

            VStack(spacing: 0) {
                VStack(spacing: 0) {
                    toolbar
                        .padding(.top, 9)

                    VStack(alignment: .leading, spacing: 8) {
                        Text("بطاقات التواصل")
                            .font(arabicFont(30))
                            .foregroundStyle(.black)
                        Text("اضغط على عبارة لتظهر بخط كبير لمن حولك")
                            .font(.system(size: 15))
                            .foregroundStyle(AppColor.gray)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.top, 2)
                }
                .padding(.horizontal, 20)

                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVGrid(columns: columns, spacing: 54) {
                            ForEach(cards) { card in
                                Button {
                                    selectedCard = card
                                } label: {
                                    CardView(card: card)
                                }
                                .buttonStyle(.plain)
                                .contextMenu {
                                    if card.icon == "text.bubble" {
                                        Button(role: .destructive) {
                                            cards.removeAll { $0.id == card.id }
                                        } label: {
                                            Label("حذف البطاقة", systemImage: "trash")
                                        }
                                    }
                                }
                            }
                        }
                        .padding(.horizontal, 20)
                        .padding(.top, 18)
                        .padding(.bottom, 20)
                    }
                    .onChange(of: cards.count) { oldCount, newCount in
                        guard newCount > oldCount, let last = cards.last else { return }
                        Task {
                            try? await Task.sleep(for: .milliseconds(400))
                            withAnimation {
                                proxy.scrollTo(last.id, anchor: .bottom)
                            }
                        }
                    }
                }

                Button {
                    showAddCard = true
                } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 30))
                        .foregroundStyle(AppColor.purple)
                        .frame(width: 56, height: 56)
                        .background(AppColor.card, in: Circle())
                }
                .padding(.top, 8)
                .padding(.bottom, 8)

                if cards.contains(where: { $0.icon == "text.bubble" }) {
                    Text("اضغط مطولًا على بطاقة أضفتها لحذفها.")
                        .font(.system(size: 13))
                        .foregroundStyle(AppColor.gray)
                        .padding(.bottom, 8)
                }
            }
        }
        .ignoresSafeArea(.keyboard)
        .sheet(item: $selectedCard) { card in
            PhraseSheet(card: card)
                .environment(\.layoutDirection, .rightToLeft)
        }
        .sheet(isPresented: $showChat) {
            PhraseSheet(card: nil)
                .environment(\.layoutDirection, .rightToLeft)
        }
        .sheet(isPresented: $showAddCard) {
            AddCardSheet { text in
                cards.append(CommCard(icon: "text.bubble", title: text, detail: text, english: ""))
            }
            .environment(\.layoutDirection, .rightToLeft)
        }
        .environment(\.layoutDirection, .rightToLeft)
        .preferredColorScheme(.light)
    }

    private var toolbar: some View {
        HStack {
            Button {
                dismiss()
            } label: {
                Image(systemName: "chevron.backward")
                    .font(.system(size: 19, weight: .semibold))
                    .foregroundStyle(.black)
                    .frame(width: 47, height: 47)
                    .background(.white.opacity(0.8), in: Circle())
                    .shadow(color: .black.opacity(0.08), radius: 8, y: 2)
            }
            Spacer()
            HStack(spacing: 24) {
                Button {
                    showChat = true
                } label: {
                    Image(systemName: "bubble.left.and.text.bubble.right.fill")
                }
                Button {
                } label: {
                    Image(systemName: "gearshape.fill")
                }
            }
            .font(.system(size: 19))
            .foregroundStyle(AppColor.purple)
            .padding(.horizontal, 16)
            .frame(height: 47)
            .background(.white.opacity(0.8), in: Capsule())
            .shadow(color: .black.opacity(0.08), radius: 8, y: 2)
        }
    }
}

struct CardView: View {
    let card: CommCard

    private var iconHeight: CGFloat {
        card.icon == "plus" ? cardIconSize - 8 : cardIconSize
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                Spacer(minLength: 0)
                Image(systemName: card.icon)
                    .resizable()
                    .scaledToFit()
                    .foregroundStyle(AppColor.purple)
                    .frame(maxWidth: 46, maxHeight: iconHeight, alignment: .trailing)
                    .frame(width: 46, height: cardIconSize, alignment: .trailing)
            }
            .environment(\.layoutDirection, .leftToRight)
            .padding(.horizontal, 19)
            .padding(.top, 18)

            Text(card.title)
                .font(arabicFont(15))
                .foregroundStyle(.black)
                .multilineTextAlignment(.center)
                .lineLimit(card.english.isEmpty ? 3 : (card.title.contains("\n") ? 2 : 1))
                .minimumScaleFactor(0.8)
                .padding(.horizontal, 6)
                .padding(.top, 16)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 132)
        .background(.white, in: RoundedRectangle(cornerRadius: 19))
        .shadow(color: AppColor.purple.opacity(0.14), radius: 8, y: 4)
    }
}

struct PhraseSheet: View {
    let card: CommCard?
    @Environment(\.dismiss) private var dismiss
    @State private var isChatting = false
    @State private var messages: [ChatMessage] = []
    @State private var draft = ""
    @State private var isDoctor = false
    @FocusState private var isFocused: Bool

    private var trimmed: String {
        draft.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Spacer()
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 19))
                        .foregroundStyle(.black)
                        .frame(width: 44, height: 44)
                        .background(.black.opacity(0.08), in: Circle())
                }
            }
            .padding(.horizontal, 32)
            .padding(.top, 24)

            if !isChatting, let card {
                VStack(spacing: 24) {
                    Text(card.detail)
                        .font(arabicFont(34))
                        .multilineTextAlignment(.center)
                        .minimumScaleFactor(0.6)

                    if !card.english.isEmpty {
                        Text(card.english)
                            .font(.system(size: 20, weight: .bold))
                            .multilineTextAlignment(.center)
                            .environment(\.layoutDirection, .leftToRight)
                    }
                }
                .foregroundStyle(.black)
                .padding(.horizontal, 24)
                .padding(.top, 80)

                Spacer(minLength: 8)
            } else {
                ScrollViewReader { proxy in
                    ScrollView {
                        VStack(spacing: 8) {
                            if let card {
                                bubble(ChatMessage(text: card.detail, isDoctor: false))
                            }
                            ForEach(messages) { message in
                                bubble(message)
                                    .id(message.id)
                            }
                        }
                        .padding(16)
                    }
                    .onChange(of: messages.count) {
                        proxy.scrollTo(messages.last?.id, anchor: .bottom)
                    }
                }

                Picker("من يكتب الآن؟", selection: $isDoctor) {
                    Text("رسالتي").tag(false)
                    Text("رد مقدم الخدمة").tag(true)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 16)
            }

            if isChatting {
                HStack(spacing: 8) {
                    TextField(isDoctor ? "يرجى كتابة ردكم هنا" : "اكتب عبارتك الخاصة", text: $draft, axis: .vertical)
                        .focused($isFocused)
                        .lineLimit(1...3)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .overlay(
                            RoundedRectangle(cornerRadius: 16)
                                .strokeBorder(AppColor.purple, lineWidth: 1)
                        )
                        .onAppear { isFocused = true }

                    Button {
                        messages.append(ChatMessage(text: trimmed, isDoctor: isDoctor))
                        draft = ""
                        isDoctor.toggle()
                    } label: {
                        Image(systemName: "arrow.up.circle.fill")
                            .font(.system(size: 32))
                            .foregroundStyle(AppColor.purple)
                    }
                    .disabled(trimmed.isEmpty)
                }
                .padding(16)
            } else {
                HStack {
                    Button {
                        isDoctor = card != nil
                        isChatting = true
                    } label: {
                        Image(systemName: "bubble.left.and.text.bubble.right.fill")
                            .font(.system(size: 22))
                            .foregroundStyle(AppColor.purple)
                            .frame(width: 56, height: 56)
                            .background(.white.opacity(0.8), in: Circle())
                            .shadow(color: .black.opacity(0.08), radius: 8, y: 2)
                    }
                    Spacer()
                }
                .padding(.horizontal, 32)
                .padding(.bottom, 32)
            }
        }
        .presentationDetents(isChatting ? [.height(464), .large] : [.height(464)])
        .presentationDragIndicator(.hidden)
        .presentationCornerRadius(32)
        .presentationBackground(.white)
        .onAppear {
            if card == nil { isChatting = true }
        }
    }

    private func bubble(_ message: ChatMessage) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(message.isDoctor ? "مقدم الخدمة" : "المستفيد")
                .font(.system(size: 13))
                .foregroundStyle(AppColor.gray)
            Text(message.text)
                .font(.system(size: 24, weight: .semibold))
                .foregroundStyle(message.isDoctor ? Color.black : Color.white)
                .padding(16)
                .background(message.isDoctor ? AppColor.lavender : AppColor.purple,
                            in: RoundedRectangle(cornerRadius: 16))
        }
        .frame(maxWidth: .infinity, alignment: message.isDoctor ? .trailing : .leading)
    }
}

struct AddCardSheet: View {
    let onAdd: (String) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var phrase = ""
    @FocusState private var isFocused: Bool

    private var trimmed: String {
        phrase.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var body: some View {
        VStack(spacing: 0) {
            CardView(card: CommCard(icon: "text.bubble",
                                    title: trimmed.isEmpty ? "عبارتك" : trimmed,
                                    detail: "", english: ""))
                .frame(width: 160)
                .padding(.top, 24)

            TextField("اكتب عبارتك الخاصة", text: $phrase)
                .focused($isFocused)
                .foregroundStyle(.black)
                .padding(.horizontal, 16)
                .frame(maxWidth: 304, minHeight: 40)
                .background(AppColor.field, in: RoundedRectangle(cornerRadius: 8))
                .overlay(
                    RoundedRectangle(cornerRadius: 8)
                        .strokeBorder(AppColor.purple, lineWidth: 1)
                )
                .padding(.top, 24)

            Button {
                onAdd(trimmed)
                dismiss()
            } label: {
                Text("تأكيد")
                    .font(.system(size: 16))
                    .foregroundStyle(.white)
                    .frame(width: 112, height: 40)
                    .background(AppColor.purple, in: RoundedRectangle(cornerRadius: 8))
            }
            .disabled(trimmed.isEmpty)
            .padding(.top, 16)

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 24)
        .presentationDetents([.height(304)])
        .presentationBackground(.white)
        .onAppear { isFocused = true }
    }
}

struct ChatMessage: Identifiable {
    let id = UUID()
    let text: String
    let isDoctor: Bool
}

#Preview {
    CommunicationCardsView()
}
