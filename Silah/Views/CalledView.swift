import SwiftUI
import Foundation
struct CalledView: View {
    @Environment(QueueViewModel.self) private var queue
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(AppSettings.self) private var settings
    @State private var hasArrived = false
    @State private var isSwaying = false
    @State private var pull = CGSize.zero
    @State private var isTorn = false
    @State private var showsGuide = false
    @Binding private var showsConfirmation: Bool
    private static let tearDistance: CGFloat = 90

    init(showsConfirmation: Binding<Bool>) {
        self._showsConfirmation = showsConfirmation
    }
    var body: some View {
        Group {
            if showsConfirmation {
                CallConfirmationCard(
                    label: queue.verificationLabel,
                    isNumber: queue.verificationIsNumber,
                    onYes: { queue.finish() },
                    onNo: { queue.retry() }
                )
                .transition(
                    reduceMotion
                    ? .opacity
                    : .opacity.combined(with: .offset(y: 16))
                )
            } else {
                ticketScreen
                    .accessibilityHidden(showsGuide)
                    .allowsHitTesting(!showsGuide)
                    .overlay {
                        if showsGuide {
                            guideOverlay
                                .transition(
                                    reduceMotion
                                    ? .opacity
                                    : .opacity.combined(
                                        with: .scale(scale: 0.96)
                                    )
                                )
                        }
                    }
                    .transition(.opacity)
            }
        }
        .animation(
            reduceMotion ? nil : .easeInOut(duration: 0.3),
            value: showsConfirmation
        )
        .animation(
            reduceMotion ? nil : .easeInOut(duration: 0.25),
            value: showsGuide
        )
        .onChange(of: showsConfirmation) { _, showing in
            if !showing {
                isTorn = false
                pull = .zero
                showsGuide = false
            }
        }
    }
    // MARK: - Guide Overlay
    private var guideOverlay: some View {
        ZStack {
            Color.black.opacity(0.26)
                .ignoresSafeArea()
                .accessibilityHidden(true)
            GeometryReader { geometry in
                ScrollView {
                    CallGuideCard(
                        label: queue.ticketLabel,
                        isArabic: settings.language.isArabic,
                        onClose: returnToTicket,
                        onShowCard: showStaffCard
                    )
                    .frame(maxWidth: 400)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                    .frame(minHeight: geometry.size.height)
                    .frame(maxWidth: .infinity)
                }
                .scrollIndicators(.hidden)
                .scrollBounceBehavior(.basedOnSize)
            }
        }
    }
    // MARK: - Ticket Screen
    private var ticketScreen: some View {
        ZStack {
            PageBackground()
            if !reduceMotion {
                Confetti()
                    .ignoresSafeArea()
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
                Spacer(minLength: 16)
                Button(action: openConfirmation) {
                    Text(
                        verbatim: settings.language.isArabic
                        ? "تأكيد"
                        : "Confirm"
                    )
                }
                .buttonStyle(.app(.strong))
                .disabled(isTorn)
                .padding(.horizontal, 28)
                .padding(.bottom, 24)
            }
        }
        .onAppear {
            guard !reduceMotion else {
                return hasArrived = true
            }
            guard !hasArrived else { return }
            withAnimation(
                .spring(duration: 0.9, bounce: 0.45)
            ) {
                hasArrived = true
            }
            withAnimation(
                .easeInOut(duration: 1.8)
                    .repeatForever(autoreverses: true)
                    .delay(0.9)
            ) {
                isSwaying = true
            }
        }
    }
    private func openConfirmation() {
        guard queue.phase == .called,
              !showsGuide,
              !showsConfirmation else {
            return
        }
        queue.acknowledgeCall()
        showsGuide = true
    }
    private func showStaffCard() {
        guard queue.phase == .called else { return }
        showsGuide = false
        showsConfirmation = true
    }
    private func returnToTicket() {
        isTorn = false
        pull = .zero
        showsGuide = false
        showsConfirmation = false
    }
    // MARK: - Title
    private var title: some View {
        VStack(spacing: 10) {
            Image(
                systemName: "bell.and.waves.left.and.right.fill"
            )
            .font(.system(size: 48))
            .foregroundStyle(Theme.brand)
            .symbolEffect(
                .variableColor.iterative,
                isActive: !reduceMotion
            )
            .accessibilityHidden(true)
            Text("It's your turn!")
                .font(.system(.largeTitle, weight: .heavy))
                .scaleEffect(hasArrived ? 1.35 : 0.6)
                .foregroundStyle(Theme.text)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .padding(.horizontal, 32)
                .accessibilityAddTraits(.isHeader)
        }
    }
    // MARK: - Ticket
    private var ticket: some View {
        VStack(spacing: 0) {
            TicketBody(label: queue.ticketLabel)
                .frame(minHeight: 130, maxHeight: 220)
        }
        .frame(maxWidth: 312)
        .rotationEffect(
            .degrees(
                reduceMotion ? 0 : (isSwaying ? 1.4 : -1.4)
            ),
            anchor: .top
        )
        .rotation3DEffect(
            .degrees(hasArrived ? 0 : -75),
            axis: (x: 1, y: 0, z: 0),
            anchor: .top
        )
        .offset(y: hasArrived ? 0 : -420)
        .padding(.horizontal, 24)
        .sensoryFeedback(
            .impact(weight: .heavy),
            trigger: isTorn
        )
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(
            Text("Ticket \(queue.ticketLabel)")
        )
    }
    private var tearGesture: some Gesture {
        DragGesture()
            .onChanged { value in
                guard !isTorn else { return }
                pull = CGSize(
                    width: value.translation.width,
                    height: max(0, value.translation.height)
                )
            }
            .onEnded { value in
                guard !isTorn else { return }
                if value.translation.height > Self.tearDistance {
                    tear()
                } else {
                    withAnimation(
                        .spring(duration: 0.4, bounce: 0.5)
                    ) {
                        pull = .zero
                    }
                }
            }
    }
    private func tear() {
        guard !reduceMotion else {
            openConfirmation()
            return
        }
        withAnimation(.easeIn(duration: 0.45)) {
            isTorn = true
        }
        Task { @MainActor in
            do {
                try await Task.sleep(for: .milliseconds(500))
            } catch {
                return
            }
            openConfirmation()
        }
    }
}
// MARK: - Confirmation Card
private struct CallConfirmationCard: View {
    let label: String
    let isNumber: Bool
    let onYes: () -> Void
    let onNo: () -> Void
    @Environment(AppSettings.self) private var settings
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var translated = false
    @State private var arabicLabel: String? = nil
    @State private var englishLabel: String? = nil
    @ScaledMetric(relativeTo: .title3) private var answerLabelHeight: CGFloat = 48
    private var isArabic: Bool {
        translated
        ? !settings.language.isArabic
        : settings.language.isArabic
    }
    private func question(arabic: Bool) -> String {
        let shownLabel = arabic ? (arabicLabel ?? label) : (englishLabel ?? label)
        if arabic {
            if isNumber {
                return "مرحبًا، أواجه صعوبة في سماع النداء. رقم انتظاري \(shownLabel)، هل حان دوري؟"
            }
            return "مرحبًا، أواجه صعوبة في سماع النداء. اسمي \(shownLabel)، هل حان دوري؟"
        }
        if isNumber {
            return "Hello, I have difficulty hearing announcements. My queue number is \(shownLabel). Is it my turn?"
        }
        return "Hello, I have difficulty hearing announcements. My name is \(shownLabel). Is it my turn?"
    }
    var body: some View {
        GeometryReader { geometry in
            ScrollView {
                VStack(spacing: 0) {
                    header

                    Spacer(minLength: 20)

                    VStack(spacing: 24) {
                        messageCard
                        answerButtons
                    }

                    Spacer(minLength: 20)

                    // نفس طول العنوان مخفي تحت، عشان الكارد يصير في نص الشاشة بالضبط
                    header
                        .hidden()
                        .accessibilityHidden(true)
                        .allowsHitTesting(false)
                }
                .frame(minHeight: geometry.size.height)
                .frame(maxWidth: 480)
                .padding(.horizontal, 24)
                .frame(maxWidth: .infinity)
            }
            .scrollIndicators(.hidden)
            .scrollBounceBehavior(.basedOnSize)
        }
        .background { PageBackground() }
        .fontDesign(.default)
        .task(id: label) {
            arabicLabel = SilaNameMatcher.displayName(label, arabic: true, isNumber: isNumber)
            englishLabel = SilaNameMatcher.displayName(label, arabic: false, isNumber: isNumber)
        }
    }

    private var header: some View {
        stableText("التحقق من النداء", "Verify your call")
            .font(.title.bold())
            .foregroundStyle(Theme.text)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity, minHeight: 44)
            .accessibilityAddTraits(.isHeader)
            .padding(.top, 2)
    }

    private var messageCard: some View {
        VStack(spacing: 18) {
            stableText(
                question(arabic: true),
                question(arabic: false)
            )
            .font(.title2.weight(.medium))
            .foregroundStyle(Theme.text)
            .multilineTextAlignment(.center)
            .fixedSize(
                horizontal: false,
                vertical: true
            )
            .frame(
                maxWidth: .infinity,
                minHeight: 132
            )
            .accessibilityAddTraits(.isStaticText)
            HStack {
                Spacer()
                Button {
                    withAnimation(
                        reduceMotion
                        ? nil
                        : .easeInOut(duration: 0.2)
                    ) {
                        translated.toggle()
                    }
                } label: {
                    Label {
                        stableText("English", "العربية")
                    } icon: {
                        Image(systemName: "globe")
                    }
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(Theme.brand)
                    .padding(.horizontal, 12)
                    .frame(minHeight: 44)
                    .background(
                        Theme.softFill,
                        in: Capsule()
                    )
                }
                .buttonStyle(.plain)
                .accessibilityHint(
                    Text(
                        verbatim: isArabic
                        ? "عرض البطاقة بالإنجليزية"
                        : "Show the card in Arabic"
                    )
                )
            }
        }
        .padding(22)
        .background {
            RoundedRectangle(cornerRadius: 24)
                .fill(Theme.card)
                .shadow(
                    color: .black.opacity(0.07),
                    radius: 10,
                    y: 4
                )
        }
        .overlay {
            RoundedRectangle(cornerRadius: 24)
                .strokeBorder(
                    Theme.brand,
                    lineWidth: 1.5
                )
                .allowsHitTesting(false)
        }
    }

    private var answerButtons: some View {
        Group {
            if typeSize.isAccessibilitySize {
                VStack(spacing: 12) {
                    yesButton
                    noButton
                }
            } else {
                HStack(spacing: 12) {
                    yesButton
                    noButton
                }
            }
        }
    }

    private func stableText(
        _ arabic: String,
        _ english: String
    ) -> some View {
        ZStack {
            Text(verbatim: arabic)
                .environment(
                    \.layoutDirection,
                    .rightToLeft
                )
                .opacity(isArabic ? 1 : 0)
                .accessibilityHidden(!isArabic)
            Text(verbatim: english)
                .environment(
                    \.layoutDirection,
                    .leftToRight
                )
                .opacity(isArabic ? 0 : 1)
                .accessibilityHidden(isArabic)
        }
    }
    private func answerLabel(_ arabic: String, _ english: String) -> some View {
        stableText(arabic, english)
            .multilineTextAlignment(.center)
            .lineLimit(typeSize.isAccessibilitySize ? 3 : 2)
            .minimumScaleFactor(0.75)
            .frame(maxWidth: .infinity)
            .frame(height: typeSize.isAccessibilitySize
                   ? answerLabelHeight * 1.5
                   : answerLabelHeight)
    }

    private var yesButton: some View {
        Button(action: onYes) {
            answerLabel("نعم، حان دورك", "Yes, it's your turn")
        }
        .buttonStyle(.app(.strong))
        .frame(maxWidth: .infinity)
    }

    private var noButton: some View {
        Button(action: onNo) {
            answerLabel("لا، يرجى الانتظار", "No, please wait")
        }
        .buttonStyle(.app(.soft))
        .frame(maxWidth: .infinity)
    }
}
// MARK: - Ticket Body
private struct TicketBody: View {
    var label: String
    var body: some View {
        ZStack {
            CalledTicketShape(corner: 22, notch: 24)
                .fill(Theme.ticketFill)
            CalledTicketShape(corner: 22, notch: 24)
                .inset(by: 14)
                .stroke(Theme.ticketLine, style: StrokeStyle(lineWidth: 1.5, lineCap: .round, dash: [7, 6]))
            Text(verbatim: label)
                .font(.system(size: 80, weight: .bold))
                .foregroundStyle(Theme.text)
                .lineLimit(1)
                .minimumScaleFactor(0.2)
                .padding(.horizontal, 40)
        }
    }
}

/// تذكرة بزوايا مقعّرة وقصّة فوق وتحت، والخط المنقط يمشي معها بنفس المسافة
private struct CalledTicketShape: InsettableShape {
    var corner: CGFloat
    var notch: CGFloat
    var insetAmount: CGFloat = 0

    func inset(by amount: CGFloat) -> CalledTicketShape {
        var copy = self
        copy.insetAmount += amount
        return copy
    }

    func path(in rect: CGRect) -> Path {
        let w = rect.width, h = rect.height, mid = rect.midX
        let d = insetAmount
        let rc = corner + d, rn = notch + d
        let c = (rc * rc - d * d).squareRoot()
        let n = (rn * rn - d * d).squareRoot()
        let a = atan2(d, c) * 180 / .pi
        let an = atan2(d, n) * 180 / .pi

        var p = Path()
        p.move(to: CGPoint(x: c, y: d))
        p.addLine(to: CGPoint(x: mid - n, y: d))
        p.addArc(center: CGPoint(x: mid, y: 0), radius: rn,
                 startAngle: .degrees(180 - an), endAngle: .degrees(an), clockwise: true)
        p.addLine(to: CGPoint(x: w - c, y: d))
        p.addArc(center: CGPoint(x: w, y: 0), radius: rc,
                 startAngle: .degrees(180 - a), endAngle: .degrees(90 + a), clockwise: true)
        p.addLine(to: CGPoint(x: w - d, y: h - c))
        p.addArc(center: CGPoint(x: w, y: h), radius: rc,
                 startAngle: .degrees(270 - a), endAngle: .degrees(180 + a), clockwise: true)
        p.addLine(to: CGPoint(x: mid + n, y: h - d))
        p.addArc(center: CGPoint(x: mid, y: h), radius: rn,
                 startAngle: .degrees(-an), endAngle: .degrees(-180 + an), clockwise: true)
        p.addLine(to: CGPoint(x: c, y: h - d))
        p.addArc(center: CGPoint(x: 0, y: h), radius: rc,
                 startAngle: .degrees(-a), endAngle: .degrees(-90 + a), clockwise: true)
        p.addLine(to: CGPoint(x: d, y: c))
        p.addArc(center: CGPoint(x: 0, y: 0), radius: rc,
                 startAngle: .degrees(90 - a), endAngle: .degrees(a), clockwise: true)
        p.closeSubpath()
        return p
    }
}
// MARK: - Ticket Stub
private struct TicketStub: View {
    var body: some View {
        Color.clear
            .frame(maxWidth: .infinity)
            .frame(maxHeight: .infinity)
            .background(
                TicketShape(cornerRadius: 22)
                    .fill(Theme.ticketStub)
            )
            .overlay(alignment: .top) {
                Line()
                    .stroke(
                        Theme.ticketLine,
                        style: StrokeStyle(
                            lineWidth: 2,
                            dash: [6, 6]
                        )
                    )
                    .frame(height: 2)
                    .padding(.horizontal, 28)
            }
            .contentShape(Rectangle())
    }
    private struct Line: Shape {
        func path(in rect: CGRect) -> Path {
            var path = Path()
            path.move(
                to: CGPoint(
                    x: rect.minX,
                    y: rect.midY
                )
            )
            path.addLine(
                to: CGPoint(
                    x: rect.maxX,
                    y: rect.midY
                )
            )
            return path
        }
    }
}
// MARK: - Confetti
private struct Confetti: View {
    @State private var start = Date()
    private static let colors = [
        Theme.sand,
        Theme.lavender,
        Theme.brand
    ]
    init() {}
    var body: some View {
        TimelineView(
            .animation(minimumInterval: 1 / 30)
        ) { timeline in
            Canvas { context, size in
                drawConfetti(
                    in: context,
                    size: size,
                    time: timeline.date.timeIntervalSince(start)
                )
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
    private func drawConfetti(
        in context: GraphicsContext,
        size: CGSize,
        time: Double
    ) {
        for index in 0..<44 {
            let delay = random(index, 1) * 1.2
            let speed = 110 + random(index, 2) * 130
            let y = (time - delay) * speed - 20
            guard y > -20,
                  y < size.height + 20 else {
                continue
            }
            let x = random(index, 3) * size.width
                + sin(time * 2 + Double(index)) * 14
            var piece = context
            piece.translateBy(x: x, y: y)
            piece.rotate(
                by: .degrees(
                    time * 90 * (random(index, 4) - 0.5)
                    + Double(index) * 40
                )
            )
            let width = 5 + random(index, 5) * 4
            let shape = Path(
                roundedRect: CGRect(
                    x: -width / 2,
                    y: -6,
                    width: width,
                    height: 12
                ),
                cornerRadius: 2
            )
            piece.fill(
                shape,
                with: .color(
                    Self.colors[index % Self.colors.count]
                )
            )
        }
    }
    private func random(
        _ index: Int,
        _ salt: Int
    ) -> Double {
        let value = sin(
            Double(index) * 12.9898
            + Double(salt) * 78.233
        ) * 43758.5453
        return value - value.rounded(.down)
    }
}
// MARK: - Call Guide Card
private struct CallGuideCard: View {
    let label: String
    let isArabic: Bool
    let onClose: () -> Void
    let onShowCard: () -> Void
    @Environment(\.accessibilityReduceMotion)
    private var reduceMotion
    @State private var replayID = 0
    @State private var animationStart = Date()
    @State private var isPlaying = true
    var body: some View {
        VStack(spacing: 14) {
            HStack(spacing: 8) {
                Image(systemName: "bell.and.waves.left.and.right.fill")
                    .font(.system(size: 26, weight: .semibold))
                    .foregroundStyle(Theme.brand)
                    .frame(width: 44, height: 44)
                    .accessibilityHidden(true)
                Text(
                    verbatim: isArabic
                    ? "تأكّد من دورك"
                    : "Verify your turn"
                )
                .font(.title2.bold())
                .foregroundStyle(Theme.text)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .accessibilityAddTraits(.isHeader)
                Button(action: onClose) {
                    Image(systemName: "xmark")
                        .font(
                            .system(
                                size: 17,
                                weight: .semibold
                            )
                        )
                        .foregroundStyle(Theme.brand)
                        .frame(width: 44, height: 44)
                        .background(
                            Theme.softFill,
                            in: Circle()
                        )
                }
                .buttonStyle(.plain)
                .accessibilityLabel(
                    Text(
                        verbatim: isArabic
                        ? "إغلاق"
                        : "Close"
                    )
                )
            }
            Text(
                verbatim: isArabic
                ? "اعرض البطاقة لموظف الاستقبال."
                : "Show the card to the receptionist."
            )
            .font(.body.weight(.medium))
            .foregroundStyle(Theme.text)
            .multilineTextAlignment(.center)
            .fixedSize(
                horizontal: false,
                vertical: true
            )
            illustration
            Button(action: onShowCard) {
                Text(
                    verbatim: isArabic
                    ? "عرض البطاقة"
                    : "Show card"
                )
            }
            .buttonStyle(.app(.strong))
        }
        .padding(16)
        .background(
            Theme.card,
            in: RoundedRectangle(cornerRadius: 28)
        )
        .shadow(
            color: .black.opacity(0.16),
            radius: 18,
            y: 8
        )
        .task(id: replayID) {
            animationStart = Date()
            isPlaying = !reduceMotion
            guard !reduceMotion else { return }
            do {
                try await Task.sleep(for: .seconds(3))
                isPlaying = false
            } catch {
                // Stop the previous animation when replayed.
            }
        }
        .onChange(of: reduceMotion) { _, _ in
            replayID += 1
        }
    }
    private var illustration: some View {
        ZStack(alignment: .bottomTrailing) {
            TimelineView(
                .animation(
                    minimumInterval: 1 / 30,
                    paused: reduceMotion || !isPlaying
                )
            ) { timeline in
                Canvas { context, size in
                    let progress =
                        reduceMotion || !isPlaying
                        ? 1.0
                        : min(
                            1.0,
                            max(
                                0.0,
                                timeline.date.timeIntervalSince(
                                    animationStart
                                ) / 3
                            )
                        )
                    ReceptionIllustration(
                        label: label,
                        isArabic: isArabic,
                        progress: progress
                    )
                    .draw(in: context, size: size)
                }
            }
            .aspectRatio(
                300.0 / 220.0,
                contentMode: .fit
            )
            .background(Color(hex: 0xEEE8F7))
            .clipShape(
                RoundedRectangle(cornerRadius: 20)
            )
            .overlay {
                RoundedRectangle(cornerRadius: 20)
                    .strokeBorder(
                        Color(hex: 0xDDD5EF),
                        lineWidth: 1
                    )
                    .allowsHitTesting(false)
            }
            .accessibilityHidden(true)
            if !reduceMotion {
                Button {
                    replayID += 1
                } label: {
                    Image(systemName: "arrow.counterclockwise")
                        .font(
                            .system(
                                size: 18,
                                weight: .medium
                            )
                        )
                        .foregroundStyle(Theme.brand)
                        .frame(width: 44, height: 44)
                        .background(
                            Theme.card,
                            in: Circle()
                        )
                        .shadow(
                            color: .black.opacity(0.08),
                            radius: 4,
                            y: 2
                        )
                }
                .buttonStyle(.plain)
                .accessibilityLabel(
                    Text(
                        verbatim: isArabic
                        ? "إعادة الحركة التوضيحية"
                        : "Replay illustration"
                    )
                )
                .padding(7)
            }
        }
        .environment(\.layoutDirection, .leftToRight)
    }
}
// MARK: - Reception Animation
private struct ReceptionIllustration {
    let label: String
    let isArabic: Bool
    let progress: Double
    private let brand = Color(hex: 0x56438B)
    private let skin = Color(hex: 0xDDAE9B)
    private let staffShirt = Color(hex: 0x8272AD)
    private let visitorShirt = Color(hex: 0x67519F)
    private let hair = Color(hex: 0x443A56)
    private let trousers = Color(hex: 0x4B3C77)
    func draw(
        in context: GraphicsContext,
        size: CGSize
    ) {
        var canvas = context
        canvas.scaleBy(
            x: size.width / 300,
            y: size.height / 220
        )
        // Background
        round(
            canvas, 0, 0, 300, 220, 0,
            Color(hex: 0xEEE8F7)
        )
        round(
            canvas, 27, 47, 110, 145, 54,
            Color(hex: 0xE2D9F1)
        )
        round(
            canvas, 213, 34, 51, 67, 25,
            Color(hex: 0xE4DCF1)
        )
        outline(
            canvas, 213, 34, 51, 67, 25,
            Color(hex: 0xD1C4E6)
        )
        round(
            canvas, 27, 16, 80, 32, 6,
            Color(hex: 0xF9F7FD)
        )
        outline(
            canvas, 27, 16, 80, 32, 6,
            Color(hex: 0xD8CCE9)
        )
        canvas.draw(
            Text(
                verbatim: isArabic
                ? "الاستقبال"
                : "Reception"
            )
            .font(
                .system(size: 12, weight: .semibold)
            )
            .foregroundColor(brand),
            at: CGPoint(x: 67, y: 32)
        )
        round(
            canvas, 15, 189, 270, 2, 1,
            Color(hex: 0xCDBEDF)
        )
        plant(canvas)
        // Receptionist
        person(
            canvas,
            x: 41,
            y: 43,
            facingLeft: false,
            staff: true
        )
        // Reception Desk
        round(
            canvas, 15, 121, 126, 69, 8,
            Color(hex: 0xB5A5D4)
        )
        round(
            canvas, 15, 121, 126, 9, 4,
            Color(hex: 0x8875B4)
        )
        round(
            canvas, 24, 151, 108, 28, 5,
            Color(hex: 0xBDAFD9)
        )
        for index in 0..<16 {
            round(
                canvas,
                27 + CGFloat(index) * 6.4,
                152, 2, 25, 1,
                Color(hex: 0xAD9BCB)
            )
        }
        outline(
            canvas, 24, 151, 108, 28, 5,
            Color(hex: 0xA494CA)
        )
        // Visitor Animation
        let approach = smooth(
            progress,
            from: 0.12,
            to: 0.60
        )
        let lift = smooth(
            progress,
            from: 0.58,
            to: 0.83
        )
        let visitorX =
            207 - CGFloat(approach) * 44
        let walking =
            progress > 0.12 && progress < 0.60
        let gait = walking
            ? sin(
                (progress - 0.12) / 0.48 * .pi * 4
            ) * 9
            : 0
        visitor(
            canvas,
            x: visitorX,
            y: 45,
            lift: lift,
            gait: gait
        )
        if progress > 0.65 {
            let halo = Color(hex: 0xB6A4D7)
                .opacity(
                    0.35 * smooth(
                        progress,
                        from: 0.65,
                        to: 0.83
                    )
                )
            canvas.stroke(
                Path(
                    ellipseIn: CGRect(
                        x: 93,
                        y: 66,
                        width: 62,
                        height: 62
                    )
                ),
                with: .color(halo),
                lineWidth: 1.5
            )
        }
    }
    // MARK: - Person Drawing
    private func person(
        _ c: GraphicsContext,
        x: CGFloat,
        y: CGFloat,
        facingLeft: Bool,
        staff: Bool
    ) {
        // Body
        round(
            c, x + 10, y + 43, 44, 69, 15,
            staff ? staffShirt : visitorShirt
        )
        // Neck
        round(c, x + 27, y + 32, 11, 15, 3, skin)
        // Collar
        polygon(c, [
            CGPoint(x: x + 23, y: y + 43),
            CGPoint(x: x + 41, y: y + 43),
            CGPoint(x: x + 32, y: y + 56)
        ], Color(hex: 0xD5C7EB))
        // Face
        ellipse(c, x + 16, y, 35, 43, skin)
        // Hair
        func point(_ px: CGFloat, _ py: CGFloat) -> CGPoint {
            CGPoint(
                x: x + (facingLeft ? 67 - px : px),
                y: y + py
            )
        }
        var cap = Path()
        cap.move(to: point(15, 20))
        cap.addCurve(
            to: point(52, 18),
            control1: point(10, -10),
            control2: point(57, -12)
        )
        cap.addQuadCurve(
            to: point(38, 10),
            control: point(45, 16)
        )
        cap.addQuadCurve(
            to: point(15, 20),
            control: point(29, 18)
        )
        cap.closeSubpath()
        c.fill(cap, with: .color(hair))
        // Eye only
        ellipse(
            c,
            x + (facingLeft ? 21 : 44),
            y + 22,
            3.2,
            4.2,
            hair
        )
        // Employee details
        if staff {
            round(
                c, x + 13, y + 62, 17, 12, 3,
                Color(hex: 0xF9F3E8)
            )
            round(
                c, x + 13, y + 62, 17, 4, 2,
                Color(hex: 0xD8BC9A)
            )
            round(
                c, x + 45, y + 69, 38, 14, 7,
                staffShirt
            )
            ellipse(
                c, x + 77, y + 70, 12, 12, skin
            )
        }
    }
    // MARK: - Visitor
    private func visitor(
        _ c: GraphicsContext,
        x: CGFloat,
        y: CGFloat,
        lift: Double,
        gait: Double
    ) {
        // Walking legs
        for index in 0..<2 {
            var leg = c
            leg.translateBy(
                x: x + CGFloat(index == 0 ? 17 : 40),
                y: y + 100
            )
            leg.rotate(
                by: .degrees(
                    index == 0 ? gait : -gait
                )
            )
            round(
                leg, -7, 0, 17, 39, 5,
                trousers
            )
            round(
                leg, -12, 36, 23, 9, 4,
                Color(hex: 0x3C3453)
            )
        }
        // The second arm hangs naturally at the visitor's side.
        var restingArm = c
        restingArm.translateBy(x: x + 51, y: y + 56)
        restingArm.rotate(by: .degrees(-12 - gait * 0.25))
        round(
            restingArm, -6, -5, 12, 50, 6,
            Color(hex: 0x7863AA)
        )
        ellipse(
            restingArm, -6, 41, 12, 12, skin
        )

        person(
            c,
            x: x,
            y: y,
            facingLeft: true,
            staff: false
        )
        // Animated Arm
        var arm = c
        arm.translateBy(
            x: x + 13,
            y: y + 56
        )
        arm.rotate(
            by: .degrees(-58 * (1 - lift))
        )
        round(
            arm, -45, -6, 50, 12, 6,
            Color(hex: 0x7863AA)
        )
        round(
            arm, -53, -6, 12, 12, 6,
            skin
        )
        // Phone
        round(
            arm, -77, -32, 33, 49, 8,
            Color(hex: 0x4B3C77)
        )
        round(
            arm, -74, -29, 27, 43, 5,
            .white
        )
        round(
            arm, -67, -25, 13, 2, 1,
            Color(hex: 0xB1A2D6)
        )
        round(
            arm, -67, 9, 13, 2, 1,
            Color(hex: 0xB1A2D6)
        )
        // Preserve original name language
        let savedText = arm.resolve(
            Text(verbatim: label)
                .font(
                    .system(
                        size: 9,
                        weight: .semibold
                    )
                )
                .foregroundColor(brand)
        )
        let textWidth = savedText.measure(
            in: CGSize(
                width: 10000,
                height: 30
            )
        ).width
        var phoneText = arm
        phoneText.translateBy(
            x: -60.5,
            y: -8
        )
        let scale = min(
            1,
            23 / max(1, textWidth)
        )
        phoneText.scaleBy(
            x: scale,
            y: scale
        )
        phoneText.draw(
            savedText,
            at: .zero
        )
    }
    // MARK: - Plant
    private func plant(
        _ c: GraphicsContext
    ) {
        round(
            c, 267, 173, 19, 17, 4,
            Color(hex: 0xC2ABC9)
        )
        for (offset, angle) in [
            (CGFloat(4), -30.0),
            (CGFloat(10), 20.0),
            (CGFloat(13), 48.0)
        ] {
            var leaf = c
            leaf.translateBy(
                x: 267 + offset,
                y: 174
            )
            leaf.rotate(
                by: .degrees(angle)
            )
            ellipse(
                leaf,
                -4,
                -28,
                9,
                28,
                Color(hex: 0xA59FBA)
            )
        }
    }
    // MARK: - Animation Helper
    private func smooth(
        _ value: Double,
        from start: Double,
        to end: Double
    ) -> Double {
        let t = min(
            1,
            max(
                0,
                (value - start) / (end - start)
            )
        )
        return t * t * (3 - 2 * t)
    }
    // MARK: - Drawing Helpers
    private func round(
        _ c: GraphicsContext,
        _ x: CGFloat,
        _ y: CGFloat,
        _ w: CGFloat,
        _ h: CGFloat,
        _ radius: CGFloat,
        _ color: Color
    ) {
        c.fill(
            Path(
                roundedRect: CGRect(
                    x: x,
                    y: y,
                    width: w,
                    height: h
                ),
                cornerRadius: radius
            ),
            with: .color(color)
        )
    }
    private func outline(
        _ c: GraphicsContext,
        _ x: CGFloat,
        _ y: CGFloat,
        _ w: CGFloat,
        _ h: CGFloat,
        _ radius: CGFloat,
        _ color: Color
    ) {
        c.stroke(
            Path(
                roundedRect: CGRect(
                    x: x,
                    y: y,
                    width: w,
                    height: h
                ),
                cornerRadius: radius
            ),
            with: .color(color),
            lineWidth: 1
        )
    }
    private func ellipse(
        _ c: GraphicsContext,
        _ x: CGFloat,
        _ y: CGFloat,
        _ w: CGFloat,
        _ h: CGFloat,
        _ color: Color
    ) {
        c.fill(
            Path(
                ellipseIn: CGRect(
                    x: x,
                    y: y,
                    width: w,
                    height: h
                )
            ),
            with: .color(color)
        )
    }
    private func polygon(
        _ c: GraphicsContext,
        _ points: [CGPoint],
        _ color: Color
    ) {
        guard let first = points.first else {
            return
        }
        var path = Path()
        path.move(to: first)
        for point in points.dropFirst() {
            path.addLine(to: point)
        }
        path.closeSubpath()
        c.fill(
            path,
            with: .color(color)
        )
    }
}
