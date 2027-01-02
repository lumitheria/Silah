import SwiftUI

/// 📖 الأون بوردنق: 4 شاشات تشرح صِلة لما يفتح التطبيق أول مرة
struct OnboardingView: View {
    var onFinish: () -> Void = {}
    @State private var page = 0
    private let pages = OnboardingPage.all
    private var isLast: Bool { page == pages.count - 1 }

    var body: some View {
        VStack(spacing: 0) {
            // النقاط يمين + تخطي يسار
            HStack {
                PageDots(count: pages.count, current: page)
                Spacer()
                if !isLast {
                    Button("تخطي") { onFinish() }
                        .font(.body.weight(.semibold))
                        .foregroundStyle(Theme.brand)
                }
            }
            .frame(height: 44)
            .padding(.horizontal, 24)

            TabView(selection: $page) {
                ForEach(pages.indices, id: \.self) { i in
                    OnboardingPageView(page: pages[i]).tag(i)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))

            // نفس زر التطبيق
            Button {
                if isLast {
                    onFinish()
                } else {
                    withAnimation(.easeInOut(duration: 0.4)) { page += 1 }
                }
            } label: {
                HStack(spacing: 10) {
                    Text(isLast ? "ابدأ الآن" : "التالي")
                    Image(systemName: "arrow.left")
                }
            }
            .buttonStyle(.app(.strong))
            .padding(.horizontal, 24)
            .padding(.vertical, 12)
        }
        .background { PageBackground() }
        .environment(\.layoutDirection, .rightToLeft)
    }
}

// MARK: - المحتوى

private struct OnboardingPage {
    enum Scene { case listen, alert, cards, permissions }
    let overline: String
    let title: String
    let body: String
    let scene: Scene

    static let all: [OnboardingPage] = [
        OnboardingPage(overline: "الاستماع",
                       title: "صِلة تسمع عنك",
                       body: "اكتب اسمك أو رقم دورك، وخلّ الجوال ينتبه للنداء بدالك. لا تراقب، إحنا نسمع عنك.",
                       scene: .listen),
        OnboardingPage(overline: "التنبيه",
                       title: "ننبهك أول ما يجي دورك",
                       body: "أول ما ينادون اسمك، ينبهك الجوال بالفلاش والاهتزاز، ويوصلك التنبيه على ساعتك بعد.",
                       scene: .alert),
        OnboardingPage(overline: "التواصل",
                       title: "بطاقات التواصل",
                       body: "اضغط على عبارة وتطلع بخط كبير لمن حولك، أو اكتب بالكيبورد الإشاري.",
                       scene: .cards),
        OnboardingPage(overline: "الأذونات",
                       title: "نحتاج إذنك",
                       body: "بتطلع لك رسائل من آبل على الجوال والساعة، اضغط «سماح» عشان نقدر نسمع النداء وننبهك.",
                       scene: .permissions)
    ]
}

private struct OnboardingPageView: View {
    let page: OnboardingPage

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            SceneCard(scene: page.scene)
                .frame(maxWidth: .infinity, minHeight: 300, maxHeight: .infinity)
                .padding(.top, 8)

            Text(page.overline)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Theme.brand)
                .padding(.top, 18)

            Text(page.title)
                .font(.system(size: 30, weight: .bold))
                .foregroundStyle(Theme.text)
                .fixedSize(horizontal: false, vertical: true)

            Text(page.body)
                .font(.body)
                .foregroundStyle(Theme.secondaryText)
                .lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 24)
        .padding(.bottom, 8)
    }
}

/// الكرت الكبير: زجاجي خفيف مرة (ستايل iOS 27)
private struct SceneCard: View {
    let scene: OnboardingPage.Scene

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 36, style: .continuous)
        ZStack {
            switch scene {
            case .listen: ListenScene()
            case .alert: AlertScene()
            case .cards: CardsScene()
            case .permissions: PermissionsScene()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .modifier(GlassCard(shape: shape))        .shadow(color: Theme.nightTop.opacity(0.10), radius: 10, y: 4)
    }
}

// MARK: - 1️⃣ الاستماع

private struct ListenScene: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: reduceMotion)) { context in
            let t = context.date.timeIntervalSinceReferenceDate
            ZStack {
                // نفس زر النبض حق التطبيق مقاساته
                PulsingMicButton(isListening: true, action: {})
                    .scaleEffect(0.8)
                    .frame(width: 270, height: 270)
                    .allowsHitTesting(false)
                Chip(icon: "ear", text: "نستمع للنداء...")
                    .offset(y: floatY(t, 0))
                    .pinned(.topLeading)
                Chip(icon: "person.fill", text: "حنين", filled: true)
                    .offset(y: floatY(t, 2))
                    .pinned(.bottomTrailing)
            }
        }
    }
}

// MARK: - 2️⃣ التنبيه

private struct AlertScene: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: reduceMotion)) { context in
            let t = context.date.timeIntervalSinceReferenceDate
            let sway = sin(t * 2 * .pi / 3.6) * 1.4          // نفس تمايل التذكرة في التطبيق
            let breathe = 1 + 0.015 * sin(t * 2 * .pi / 3)   // الساعة تتنفس بهدوء
            ZStack {
                MiniTicket(label: "حنين")
                    .frame(width: 250)
                    .rotationEffect(.degrees(sway), anchor: .top)
                    .offset(x: 40, y: -6)
                WatchFrame { WatchTurnScreen() }
                    .scaleEffect(breathe)
                    .offset(x: -80, y: 72)
                Chip(icon: "bell.fill", text: "جا دورك!", filled: true)
                    .offset(y: floatY(t, 0))
                    .pinned(.topLeading)
                Chip(icon: "flashlight.on.fill", text: "فلاش واهتزاز")
                    .offset(y: floatY(t, 2))
                    .pinned(.topTrailing)
            }
        }
    }
}

/// نفس تذكرة التطبيق (TicketShape + ألوان Theme) بدون الجزء السفلي
private struct MiniTicket: View {
    let label: String

    var body: some View {
        ZStack {
            WatchTicketShape(corner: 20, notch: 18)
                .fill(Theme.ticketFill)
            WatchTicketShape(corner: 20, notch: 18)
                .inset(by: 13)
                .stroke(Theme.ticketLine, style: StrokeStyle(lineWidth: 1.5, lineCap: .round, dash: [7, 6]))
            Text(verbatim: label)
                .font(.system(size: 52, weight: .bold))
                .foregroundStyle(Theme.text)
                .lineLimit(1)
                .minimumScaleFactor(0.3)
                .padding(.horizontal, 26)
        }
        .frame(height: 160)
    }
}
/// تذكرة فيها قصّة دائرية فوق وتحت
private struct DoubleNotchTicket: Shape {
    var cornerRadius: CGFloat
    var notchRadius: CGFloat

    func path(in r: CGRect) -> Path {
        let c = cornerRadius, n = notchRadius
        var p = Path()
        p.move(to: CGPoint(x: r.minX + c, y: r.minY))
        p.addLine(to: CGPoint(x: r.midX - n, y: r.minY))
        p.addArc(center: CGPoint(x: r.midX, y: r.minY), radius: n,
                 startAngle: .degrees(180), endAngle: .degrees(0), clockwise: true)
        p.addLine(to: CGPoint(x: r.maxX - c, y: r.minY))
        p.addArc(center: CGPoint(x: r.maxX - c, y: r.minY + c), radius: c,
                 startAngle: .degrees(-90), endAngle: .degrees(0), clockwise: false)
        p.addLine(to: CGPoint(x: r.maxX, y: r.maxY - c))
        p.addArc(center: CGPoint(x: r.maxX - c, y: r.maxY - c), radius: c,
                 startAngle: .degrees(0), endAngle: .degrees(90), clockwise: false)
        p.addLine(to: CGPoint(x: r.midX + n, y: r.maxY))
        p.addArc(center: CGPoint(x: r.midX, y: r.maxY), radius: n,
                 startAngle: .degrees(0), endAngle: .degrees(-180), clockwise: true)
        p.addLine(to: CGPoint(x: r.minX + c, y: r.maxY))
        p.addArc(center: CGPoint(x: r.minX + c, y: r.maxY - c), radius: c,
                 startAngle: .degrees(90), endAngle: .degrees(180), clockwise: false)
        p.addLine(to: CGPoint(x: r.minX, y: r.minY + c))
        p.addArc(center: CGPoint(x: r.minX + c, y: r.minY + c), radius: c,
                 startAngle: .degrees(180), endAngle: .degrees(270), clockwise: false)
        p.closeSubpath()
        return p
    }
}

private struct DashLine: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.midY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
        return path
    }
}

/// ⌚ فريم ساعة حقيقي (علبة + إطار أسود + تاج + زر + سوار)
private struct WatchFrame<Screen: View>: View {
    @ViewBuilder var screen: Screen

    var body: some View {
        VStack(spacing: -6) {
            ZStack {
                RoundedRectangle(cornerRadius: 34, style: .continuous)
                    .fill(Color(obHex: 0x3A3842))
                RoundedRectangle(cornerRadius: 34, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.18), lineWidth: 1)
                RoundedRectangle(cornerRadius: 29, style: .continuous)
                    .fill(Color.black)
                    .padding(5)
                screen
                    .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                    .padding(11)
            }
            .frame(width: 118, height: 140)
            .overlay(alignment: .trailing) {
                VStack(spacing: 8) {
                    RoundedRectangle(cornerRadius: 4).fill(Color(obHex: 0x5A5763)).frame(width: 7, height: 24)
                    RoundedRectangle(cornerRadius: 3).fill(Color(obHex: 0x4A4752)).frame(width: 5, height: 30)
                }
                .offset(x: 5)
            }
            .zIndex(1)
        }
        .environment(\.layoutDirection, .leftToRight)   // التاج يمين زي الساعة الحقيقية
    }

    private var band: some View {
        RoundedRectangle(cornerRadius: 14, style: .continuous)
            .fill(Color(obHex: 0x24222B))
            .frame(width: 88, height: 34)
    }
}

/// نفس شاشة «جاء دورك» في تطبيق الساعة (WatchTurnView)
private struct WatchTurnScreen: View {
    var name: String = "حنين"

    var body: some View {
        VStack(spacing: 4) {
            Text("جاء دورك")
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(.white)

            ZStack {
                WatchTicketShape(corner: 8, notch: 7)
                    .fill(Color.silaSoft)
                WatchTicketShape(corner: 8, notch: 7)
                    .inset(by: 5)
                    .stroke(Color.silaPrimary.opacity(0.6),
                            style: StrokeStyle(lineWidth: 0.8, lineCap: .round, dash: [1.5, 2]))
                
                Text(verbatim: name)
                    .font(.system(size: 24, weight: .bold, design: .rounded))
                    .foregroundStyle(Color.silaPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.4)
                    .padding(.horizontal, 10)
            }
            .frame(width: 84, height: 60)

            Text("تم")
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 84, height: 20)
                .background(Capsule().fill(Color.silaPrimary))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.black)
    }
}
// MARK: - 3️⃣ بطاقات التواصل

private struct CardsScene: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let phrases: [(symbol: String, title: String, english: String)] = [
        ("ear.trianglebadge.exclamationmark", "أنا أصم، اكتب لي لو سمحت", "I'm deaf. Please write to me."),
        ("figure.dress.line.vertical.figure", "أين دورة المياه؟", "Where is the bathroom?"),
        ("moon.stars", "وين المصلى؟", "Where is the prayer room?"),
        ("exclamationmark.bubble", "أحتاج مساعدة", "I need help.")
    ]

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: reduceMotion)) { context in
            let t = context.date.timeIntervalSinceReferenceDate
            let idx = Int(t / 3.5) % phrases.count     // بطاقة جديدة كل 3.5 ثانية
            VStack(spacing: 14) {
                Spacer(minLength: 58)
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)],
                          spacing: 14) {
                    ForEach(phrases.indices, id: \.self) { i in
                        CardTile(symbol: phrases[i].symbol, title: phrases[i].title, selected: i == idx)
                    }
                }
                // العبارة بخط كبير (زي الشيت في التطبيق)
                VStack(spacing: 8) {
                    SignVideoView(names: SignVideos.names(for: phrases[idx].symbol))
                        .id(idx)
                        .aspectRatio(16/9, contentMode: .fit)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .padding(.horizontal, 12)
                    Text(verbatim: phrases[idx].title)
                        .font(.title2.bold())
                    Text(verbatim: phrases[idx].english)
                        .font(.subheadline.bold())
                }
                .foregroundStyle(Theme.text)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .background {
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .fill(Theme.card)
                        .shadow(color: Theme.nightTop.opacity(0.15), radius: 10, y: 4)
                }
                Spacer(minLength: 12)
            }
            .padding(.horizontal, 20)
            .animation(.easeInOut(duration: 0.6), value: idx)
            .overlay {
                Chip(icon: "hand.raised", text: "الكيبورد الإشاري")
                    .offset(y: floatY(t, 1))
                    .pinned(.topLeading)
            }
        }
    }
}

/// نفس CardFace حق التطبيق، بس أصغر
private struct CardTile: View {
    let symbol: String
    let title: String
    let selected: Bool

    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: symbol)
                .resizable()
                .scaledToFit()
                .foregroundStyle(Theme.brand)
                .frame(maxWidth: 34, maxHeight: symbol == "plus" ? 20 : 26, alignment: .leading)
                .frame(height: 26)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 14)
            Text(verbatim: title)
                .font(.subheadline.bold())
                .foregroundStyle(Theme.text)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .minimumScaleFactor(0.6)
                .padding(.horizontal, 6)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
        .padding(.top, 14)
        .padding(.bottom, 6)
        .frame(maxWidth: .infinity)
        .frame(height: 92)
        .background {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(selected ? Theme.softFillPressed : Theme.tile)
                .shadow(color: Theme.nightTop.opacity(0.2), radius: 6, y: 3)
        }
        .scaleEffect(selected ? 0.97 : 1)
    }
}

// MARK: - 4️⃣ الأذونات (نفس رسائل آبل)

private struct PermissionsScene: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let alerts: [(title: String, message: String)] = [
        ("يطلب «صِلة» إذن الوصول إلى الميكروفون",
         "عشان نسمع النداء ونلقى اسمك."),
        ("يطلب «صِلة» إذن الوصول إلى التعرف على الكلام",
         "عشان نحوّل النداء لكلام مكتوب، وكله على جهازك."),
        ("يود «صِلة» أن يرسل لك إشعارات",
         "قد تتضمن الإشعارات تنبيهات وأصوات وشارات أيقونات.")
    ]

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: reduceMotion)) { context in
            let t = context.date.timeIntervalSinceReferenceDate
            let step = Int(t / 3.5) % 4                          // رسالة جديدة كل 3.5 ثانية
            let local = t.truncatingRemainder(dividingBy: 3.5)
            let pressed = local > 2.6 && local < 3.0              // «سماح» ينضغط
            ZStack {
                if step < 3 {
                    SystemAlert(title: alerts[step].title, message: alerts[step].message, pressed: pressed)
                        .id(step)
                        .transition(.opacity.combined(with: .scale(scale: 0.95)))
                } else {
                    WatchFrame { WatchPermissionScreen(pressed: pressed) }
                        .transition(.opacity.combined(with: .scale(scale: 0.95)))
                }
                Chip(icon: step == 3 ? "applewatch" : "iphone",
                     text: step == 3 ? "وعلى ساعتك بعد" : "على جوالك",
                     filled: step == 3)
                    .offset(y: floatY(t, 0))
                    .pinned(.topLeading)
                PageDots(count: 4, current: step)
                    .pinned(.bottom)
            }
            .animation(.easeInOut(duration: 0.5), value: step)
        }
    }
}

/// رسالة آبل (ستايل iOS 27)
private struct SystemAlert: View {
    let title: String
    let message: String
    let pressed: Bool

    var body: some View {
        VStack(spacing: 14) {
            VStack(spacing: 6) {
                Text(title)
                    .font(.system(size: 15, weight: .semibold))
                Text(message)
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
            }
            .multilineTextAlignment(.center)
            HStack(spacing: 8) {
                Text("عدم السماح")
                    .font(.system(size: 14, weight: .semibold))
                    .frame(maxWidth: .infinity)
                    .frame(height: 40)
                    .background(Capsule().fill(Color.primary.opacity(0.08)))
                Text("سماح")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 40)
                    .background(Capsule().fill(Color.blue.opacity(pressed ? 0.7 : 1)))
                    .scaleEffect(pressed ? 0.96 : 1)
            }
        }
        .foregroundStyle(Color.primary)
        .padding(18)
        .frame(width: 264)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 30, style: .continuous))
        .shadow(color: Color.black.opacity(0.12), radius: 20, y: 8)
    }
}

private struct WatchPermissionScreen: View {
    let pressed: Bool

    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: "bell.badge.fill")
                .font(.system(size: 18))
                .foregroundStyle(Color.silaSoft)
            Text("«صِلة» تبي ترسل لك تنبيهات")
                .font(.system(size: 8, weight: .semibold))
                .foregroundStyle(.white)
                .multilineTextAlignment(.center)
            Text("سماح")
                .font(.system(size: 9, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 64, height: 20)
                .background(Capsule().fill(Color.blue.opacity(pressed ? 0.7 : 1)))
                .scaleEffect(pressed ? 0.94 : 1)
        }
        .padding(6)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.black)
    }
}

// MARK: - قطع مشتركة

private struct Chip: View {
    var icon: String? = nil
    let text: String
    var filled = false

    var body: some View {
        HStack(spacing: 6) {
            if let icon { Image(systemName: icon) }
            Text(text)
        }
        .font(.subheadline.weight(.semibold))
        .foregroundStyle(filled ? Color.white : Theme.text)
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(Capsule().fill(filled ? Theme.brand : Theme.card))
        .shadow(color: Theme.nightTop.opacity(0.1), radius: 8, y: 4)
    }
}

private struct PageDots: View {
    let count: Int
    let current: Int

    var body: some View {
        HStack(spacing: 6) {
            ForEach(0..<count, id: \.self) { i in
                Capsule()
                    .fill(i == current ? Theme.brand : Theme.brand.opacity(0.2))
                    .frame(width: i == current ? 28 : 8, height: 8)
            }
        }
        .animation(.easeInOut(duration: 0.4), value: current)
    }
}

/// طفو هادي جدًا للشارات (بطيء عشان ما يزعج العين)
private func floatY(_ t: Double, _ phase: Double) -> CGFloat {
    CGFloat(sin(t * 0.9 + phase) * 3)
}

private extension View {
    func pinned(_ alignment: Alignment) -> some View {
        frame(maxWidth: .infinity, maxHeight: .infinity, alignment: alignment)
            .padding(18)
    }
}

private extension Color {
    init(obHex hex: UInt32) {
        self.init(red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255)
    }
}

#Preview {
    OnboardingView()
}


/// نفس شكل تذكرة الساعة (زوايا مقعّرة + قصّة فوق وتحت)
private struct WatchTicketShape: InsettableShape {
    var corner: CGFloat = 12
    var notch: CGFloat = 10
    var insetAmount: CGFloat = 0

    func inset(by amount: CGFloat) -> WatchTicketShape {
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

/// زجاج آبل على iOS 26، ولون عادي على الأقدم
private struct GlassCard: ViewModifier {
    let shape: RoundedRectangle

    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content.glassEffect(.regular.tint(Color(obHex: 0xE6E3DD).opacity(0.6)), in: shape)
        } else {
            content.background(Color(obHex: 0xE6E3DD), in: shape)
        }
    }
}
