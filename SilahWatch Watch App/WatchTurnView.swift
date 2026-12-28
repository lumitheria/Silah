import SwiftUI

/// ⌚ شاشة الساعة 2: جاء دورك
struct WatchTurnView: View {
    var number: String = "حنين"
    var onDone: () -> Void = {}       // زر «تم»
    var onRelisten: () -> Void = {}   // زر ↻

    @State private var burst = 0      // كل ما يزيد، تنفجر القصاصات 🎉
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 6) {
            Text("جاء دورك")
                .font(.title3)
                .foregroundStyle(.white)

            // 🎫 التذكرة + 🎉 الانفجار من وراها
            ZStack {
                ConfettiBurst(trigger: burst)

                TicketShape(corner: 13, notch: 11)
                    .fill(Color.silaSoft)

                // الخط المتقطّع: نفس الشكل، بس داخل 8 نقاط ومتوازي معه
                TicketShape(corner: 13, notch: 11)
                    .inset(by: 8)
                    .stroke(Color.silaPrimary.opacity(0.6),
                            style: StrokeStyle(lineWidth: 1, lineCap: .round, dash: [2, 3]))

                Text(number)
                    .font(.system(size: 46, weight: .bold, design: .rounded))
                    .foregroundStyle(Color.silaPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.4)
                    .padding(.horizontal, 18)
            }
            .frame(width: 136, height: 110)

            // زر «تم»
            // زر «تم»: زجاج سائل بلون صِلة البنفسجي
            // زر «تم»
            WatchGlassButton(title: "تم", action: onDone)
                .padding(.top, 4)
        }
        .padding(.top, -6)   // يرفع «جاء دورك» لفوق
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(Color.black)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button(action: onRelisten) {
                    Image(systemName: "arrow.clockwise")
                }
                .accessibilityLabel("ارجع للاستماع")
            }
        }
        // 🎉 تنفجر كل ثانيتين، إلا لو اليوزر مفعّل «تقليل الحركة»
        .task {
            guard !reduceMotion else { return }
            while !Task.isCancelled {
                burst += 1
                try? await Task.sleep(for: .seconds(2))
            }
        }
    }
}

/// 🎉 قصاصات ملوّنة تطير من النص لبرا
struct ConfettiBurst: View {
    var trigger: Int
    private let count = 100
    private let colors: [Color] = [
        .silaPrimary, .silaSoft,
        Color(hex: 0xD9A76C),   // ذهبي
        Color(hex: 0xB9DAD5),   // أخضر بحري
        Color(hex: 0xC8DDE8)    // سماوي
    ]

    var body: some View {
        KeyframeAnimator(initialValue: 0.0, trigger: trigger) { p in
            ZStack {
                ForEach(0..<count, id: \.self) { i in
                    let angle = Double(i) / Double(count) * 2 * .pi
                    let distance = [100.0, 86, 72][i % 3] * p
                    let isSquare = i.isMultiple(of: 3)

                    RoundedRectangle(cornerRadius: 1.5)
                        .fill(colors[i % colors.count])
                        .frame(width: isSquare ? 6 : 4, height: isSquare ? 6 : 10)
                        .rotationEffect(.degrees(Double(i) * 40 + p * 200))
                        .offset(x: cos(angle) * distance, y: sin(angle) * distance)
                        .opacity(p < 0.6 ? 1 : max(0, (1 - p) / 0.4))
                }
            }
        } keyframes: { _ in
            CubicKeyframe(1.0, duration: 1.2)
        }
        .accessibilityHidden(true)
    }
}

/// 🎫 شكل التذكرة: زوايا مقعّرة + قصّة نص فوق ونص تحت
/// InsettableShape = نقدر نسوي منه نسخة «داخلية» متوازية بالضبط
struct TicketShape: InsettableShape {
    var corner: CGFloat = 12
    var notch: CGFloat = 10
    var insetAmount: CGFloat = 0

    func inset(by amount: CGFloat) -> TicketShape {
        var copy = self
        copy.insetAmount += amount
        return copy
    }

    func path(in rect: CGRect) -> Path {
        let w = rect.width, h = rect.height, mid = rect.midX
        let d = insetAmount
        let rc = corner + d                       // نص قطر الزاوية (يكبر مع الإزاحة)
        let rn = notch + d                        // نص قطر القصّة (يكبر مع الإزاحة)
        let c = (rc * rc - d * d).squareRoot()    // وين تلتقي الزاوية بالحافة
        let n = (rn * rn - d * d).squareRoot()    // وين تلتقي القصّة بالحافة
        let a = atan2(d, c) * 180 / .pi           // زاوية صغيرة للتصحيح
        let an = atan2(d, n) * 180 / .pi

        var p = Path()
        p.move(to: CGPoint(x: c, y: d))
        // فوق + القصّة
        p.addLine(to: CGPoint(x: mid - n, y: d))
        p.addArc(center: CGPoint(x: mid, y: 0), radius: rn,
                 startAngle: .degrees(180 - an), endAngle: .degrees(an), clockwise: true)
        p.addLine(to: CGPoint(x: w - c, y: d))
        // زاوية فوق يمين
        p.addArc(center: CGPoint(x: w, y: 0), radius: rc,
                 startAngle: .degrees(180 - a), endAngle: .degrees(90 + a), clockwise: true)
        p.addLine(to: CGPoint(x: w - d, y: h - c))
        // زاوية تحت يمين
        p.addArc(center: CGPoint(x: w, y: h), radius: rc,
                 startAngle: .degrees(270 - a), endAngle: .degrees(180 + a), clockwise: true)
        // تحت + القصّة
        p.addLine(to: CGPoint(x: mid + n, y: h - d))
        p.addArc(center: CGPoint(x: mid, y: h), radius: rn,
                 startAngle: .degrees(-an), endAngle: .degrees(-180 + an), clockwise: true)
        p.addLine(to: CGPoint(x: c, y: h - d))
        // زاوية تحت يسار
        p.addArc(center: CGPoint(x: 0, y: h), radius: rc,
                 startAngle: .degrees(-a), endAngle: .degrees(-90 + a), clockwise: true)
        p.addLine(to: CGPoint(x: d, y: c))
        // زاوية فوق يسار
        p.addArc(center: CGPoint(x: 0, y: 0), radius: rc,
                 startAngle: .degrees(90 - a), endAngle: .degrees(a), clockwise: true)
        p.closeSubpath()
        return p
    }
}

#Preview {
    NavigationStack { WatchTurnView() }
}
