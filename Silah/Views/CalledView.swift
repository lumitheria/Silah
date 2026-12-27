import SwiftUI

/// Shows the detected ticket, then lets the service provider verify the call.
struct CalledView: View {
    @Environment(QueueViewModel.self) private var queue
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hasArrived = false
    @State private var isSwaying = false
    @State private var pull = CGSize.zero
    @State private var isTorn = false
    @State private var showsConfirmation = false
    @Environment(AppSettings.self) private var settings

    private static let tearDistance: CGFloat = 90

    init() {}

    var body: some View {
        Group {
            if showsConfirmation {
                CallConfirmationCard(
                    label: queue.ticketLabel,
                    isNumber: queue.detectedCall?.kind == .number,
                    onBack: returnToTicket,
                    onYes: { queue.finish() },
                    onNo: { queue.retry() }
                )
                .transition(reduceMotion ? .opacity : .opacity.combined(with: .offset(y: 16)))
            } else {
                ticketScreen
                    .transition(.opacity)
            }
        }
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.3),
                   value: showsConfirmation)
    }

    private var ticketScreen: some View {
        ZStack {
            PageBackground()
            if !reduceMotion {
                Confetti().ignoresSafeArea()
            }
            VStack(spacing: 0) {
                Spacer(minLength: 12)
                title
                if let call = queue.displayedCall {
                    SilaDetectedText(call: call)
                        .padding(.top, 16)
                        .padding(.horizontal, 24)
                }
                Spacer(minLength: 16)
                ticket
                Label {
                    Text(verbatim: settings.language.isArabic
                         ? "اسحب الجزء السفلي للتحقق"
                         : "Pull the stub down to verify")
                } icon: {
                    Image(systemName: "chevron.compact.down")
                }
                .font(.footnote)
                .foregroundStyle(Theme.secondaryText)
                .opacity(isTorn ? 0 : 1)
                .padding(.top, 14)
                .accessibilityHidden(true)

                Spacer(minLength: 16)
                Button(action: openConfirmation) {
                    Text(verbatim: settings.language.isArabic ? "تأكيد" : "Confirm")
                }
                .buttonStyle(.app(.strong))
                .disabled(isTorn)
                .padding(.horizontal, 28)
                .padding(.bottom, 24)
            }
        }
        .onAppear {
            guard !reduceMotion else { return hasArrived = true }
            guard !hasArrived else { return }
            withAnimation(.spring(duration: 0.9, bounce: 0.45)) { hasArrived = true }
            withAnimation(.easeInOut(duration: 1.8).repeatForever(autoreverses: true).delay(0.9)) { isSwaying = true }
        }
    }

    private func openConfirmation() {
        guard queue.phase == .called, !showsConfirmation else { return }
        queue.acknowledgeCall()
        showsConfirmation = true
    }

    private func returnToTicket() {
        isTorn = false
        pull = .zero
        showsConfirmation = false
    }

    private var title: some View {
        VStack(spacing: 10) {
            Image(systemName: "bell.and.waves.left.and.right.fill")
                .font(.system(size: 34))
                .foregroundStyle(Theme.brand)
                .symbolEffect(.variableColor.iterative, isActive: !reduceMotion)
                .accessibilityHidden(true)
            Text("It's your turn!")
                .font(.system(.largeTitle, weight: .heavy))
                .scaleEffect(hasArrived ? 1.15 : 0.6)
                .foregroundStyle(Theme.text)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .padding(.horizontal, 32)
                .accessibilityAddTraits(.isHeader)
        }
    }

    private var ticket: some View {
        VStack(spacing: 0) {
            TicketBody(label: queue.ticketLabel)
                .frame(minHeight: 130, maxHeight: 220)
            TicketStub(waitedTime: queue.waitedTime)
                .frame(height: 90)
                .rotationEffect(.degrees(isTorn ? 24 : pull.height / 18), anchor: .topLeading)
                .offset(x: pull.width * 0.4, y: isTorn ? 700 : pull.height)
                .opacity(isTorn ? 0 : 1)
                .gesture(tearGesture)
        }
        .frame(maxWidth: 312)
        .rotationEffect(.degrees(reduceMotion ? 0 : (isSwaying ? 1.4 : -1.4)), anchor: .top)
        .rotation3DEffect(.degrees(hasArrived ? 0 : -75), axis: (x: 1, y: 0, z: 0), anchor: .top)
        .offset(y: hasArrived ? 0 : -420)
        .padding(.horizontal, 24)
        .sensoryFeedback(.impact(weight: .heavy), trigger: isTorn)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Ticket \(queue.ticketLabel)"))
    }

    private var tearGesture: some Gesture {
        DragGesture()
            .onChanged { value in
                guard !isTorn else { return }
                pull = CGSize(width: value.translation.width, height: max(0, value.translation.height))
            }
            .onEnded { value in
                guard !isTorn else { return }
                if value.translation.height > Self.tearDistance {
                    tear()
                } else {
                    withAnimation(.spring(duration: 0.4, bounce: 0.5)) { pull = .zero }
                }
            }
    }

    private func tear() {
        guard !reduceMotion else {
            openConfirmation()
            return
        }
        withAnimation(.easeIn(duration: 0.45)) { isTorn = true }
        Task { @MainActor in
            do {
                try await Task.sleep(for: .milliseconds(500))
            } catch { return }
            // Pulling the ticket must not bypass the service provider's verification.
            openConfirmation()
        }
    }
}

/// A dedicated communication card. The user's saved name/number is shown
/// exactly as entered; it is not inferred from an uncertain transcription.
private struct CallConfirmationCard: View {
    let label: String
    let isNumber: Bool
    let onBack: () -> Void
    let onYes: () -> Void
    let onNo: () -> Void

    @Environment(AppSettings.self) private var settings
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var translated = false

    private var isArabic: Bool {
        translated ? !settings.language.isArabic : settings.language.isArabic
    }

    private var question: String {
        if isArabic {
            if isNumber {
                return "مرحبًا، أواجه صعوبة في سماع النداء. رقم انتظاري \(label)، هل حان دوري؟"
            }

            return "مرحبًا، أواجه صعوبة في سماع النداء. اسمي \(label)، هل حان دوري؟"
        }

        if isNumber {
            return "Hello, I have difficulty hearing announcements. My queue number is \(label). Is it my turn?"
        }

        return "Hello, I have difficulty hearing announcements. My name is \(label). Is it my turn?"
    }
    

    var body: some View {
        FittingPage {
            HStack(spacing: 12) {
                Button(action: onBack) {
                    Image(systemName: "chevron.backward")
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(Theme.brand)
                        .frame(width: 44, height: 44)
                        .background(Theme.softFill, in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(verbatim: isArabic ? "الرجوع للتذكرة" : "Back to ticket"))

                Text(verbatim: isArabic ? "التحقق من النداء" : "Verify your call")
                    .font(.title.bold())
                    .foregroundStyle(Theme.text)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 0)
            }
            .padding(.top, 16)

            Spacer(minLength: 32)

            VStack(spacing: 18) {
                Text(verbatim: question)
                    .font(.title2.weight(.medium))
                    .foregroundStyle(Theme.text)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, minHeight: 132)
                    .accessibilityAddTraits(.isStaticText)

                HStack {
                    Spacer()
                    Button {
                        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.2)) {
                            translated.toggle()
                        }
                    } label: {
                        Label {
                            Text(verbatim: isArabic ? "English" : "العربية")
                        } icon: {
                            Image(systemName: "globe")
                        }
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(Theme.brand)
                            .padding(.horizontal, 12)
                            .frame(minHeight: 44)
                            .background(Theme.softFill, in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint(Text(verbatim: isArabic ? "عرض البطاقة بالإنجليزية" : "Show the card in Arabic"))
                }
            }
            .padding(22)
            .background {
                RoundedRectangle(cornerRadius: 24)
                    .fill(Theme.card)
                    .shadow(color: .black.opacity(0.07), radius: 10, y: 4)
            }
            .overlay {
                RoundedRectangle(cornerRadius: 24)
                    .strokeBorder(Theme.brand, lineWidth: 1.5)
                    .allowsHitTesting(false)
            }

            if typeSize.isAccessibilitySize {
                VStack(spacing: 12) {
                    yesButton
                    noButton
                }
                .padding(.top, 24)
            } else {
                ButtonPair {
                    yesButton
                    noButton
                }
                .padding(.top, 24)
            }

            Spacer(minLength: 32)
        }
        .padding(.horizontal, 24)
        .background { PageBackground() }
        .environment(\.layoutDirection, isArabic ? .rightToLeft : .leftToRight)
        .fontDesign(.default)
    }

    private var yesButton: some View {
        Button(action: onYes) {
            Text(verbatim: isArabic ? "نعم، حان دورك" : "Yes, it's your turn")
        }
        .buttonStyle(.app(.strong))
    }

    private var noButton: some View {
        Button(action: onNo) {
            Text(verbatim: isArabic ? "لا، يرجى الانتظار" : "No, please wait")
        }
        .buttonStyle(.app(.soft))
    }
}

private struct TicketBody: View {
    var label: String

    var body: some View {
        ZStack {
            TicketShape(cornerRadius: 22, notchRadius: 26)
                .fill(Theme.ticketFill)
            TicketShape(cornerRadius: 16, notchRadius: 20)
                .stroke(Theme.ticketLine, style: StrokeStyle(lineWidth: 1.5, dash: [7, 6]))
                .padding(16)
            Text(verbatim: label)
                .font(.system(size: 104, weight: .bold))
                .foregroundStyle(Theme.text)
                .lineLimit(1)
                .minimumScaleFactor(0.2)
                .padding(.horizontal, 36)
                .padding(.top, 24)
                .padding(.bottom, 12)
        }
    }
}

/// The part that tears off, with how long the user waited.
private struct TicketStub: View {
    var waitedTime: TimeInterval
    @Environment(AppSettings.self) private var settings

    init(waitedTime: TimeInterval) {
        self.waitedTime = waitedTime
    }

    private var duration: String {
        let seconds = max(1, Int(waitedTime))
        let units: Set<Duration.UnitsFormatStyle.Unit> = seconds < 60 ? [.seconds] : [.hours, .minutes]
        return Duration.seconds(seconds).formatted(
            .units(allowed: units, width: .wide).locale(settings.language.locale)
        )
    }

    var body: some View {
        VStack(spacing: 4) {
            Text("You waited")
                .font(.footnote)
                .foregroundStyle(Theme.secondaryText)
            Text(verbatim: duration)
                .font(.title2.bold())
                .foregroundStyle(Theme.text)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.5)
        .padding(.horizontal, 26)
        .frame(maxWidth: .infinity)
        .frame(maxHeight: .infinity)
        .background(TicketShape(cornerRadius: 22).fill(Theme.ticketStub))
        .overlay(alignment: .top) {
            Line()
                .stroke(Theme.ticketLine, style: StrokeStyle(lineWidth: 2, dash: [6, 6]))
                .frame(height: 2)
                .padding(.horizontal, 28)
        }
        .contentShape(Rectangle())
    }

    private struct Line: Shape {
        func path(in rect: CGRect) -> Path {
            var path = Path()
            path.move(to: CGPoint(x: rect.minX, y: rect.midY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
            return path
        }
    }
}

/// One shower of confetti.
private struct Confetti: View {
    @State private var start = Date()

    private static let colors = [Theme.sand, Theme.lavender, Theme.brand]

    init() {}

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30)) { timeline in
            Canvas { context, size in
                drawConfetti(in: context, size: size, time: timeline.date.timeIntervalSince(start))
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func drawConfetti(in context: GraphicsContext, size: CGSize, time: Double) {
        for index in 0..<44 {
            let delay = random(index, 1) * 1.2
            let speed = 110 + random(index, 2) * 130
            let y = (time - delay) * speed - 20
            guard y > -20, y < size.height + 20 else { continue }
            let x = random(index, 3) * size.width + sin(time * 2 + Double(index)) * 14

            var piece = context
            piece.translateBy(x: x, y: y)
            piece.rotate(by: .degrees(time * 90 * (random(index, 4) - 0.5) + Double(index) * 40))
            let width = 5 + random(index, 5) * 4
            let shape = Path(roundedRect: CGRect(x: -width / 2, y: -6, width: width, height: 12), cornerRadius: 2)
            piece.fill(shape, with: .color(Self.colors[index % Self.colors.count]))
        }
    }

    /// The same "random" number for a piece on every frame.
    private func random(_ index: Int, _ salt: Int) -> Double {
        let value = sin(Double(index) * 12.9898 + Double(salt) * 78.233) * 43758.5453
        return value - value.rounded(.down)
    }
}
