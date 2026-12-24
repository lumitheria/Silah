import SwiftUI
import AVFoundation
import AudioToolbox
import UIKit

struct ContentView: View {
    enum AlertType: String, CaseIterable, Identifiable {
        case long = "طويل"
        case short = "قصير"
        case flash = "فلاش"

        var id: String { rawValue }

        var iconName: String {
            switch self {
            case .flash: return "flashlight.on.fill"
            case .short: return "bell.fill"
            case .long: return "bell.and.waves.left.and.right.fill"
            }
        }

        var exampleText: String {
            switch self {
            case .short:
                return "مثال (قصير): اهتزاز متكرر لمدة ٣ ثوانٍ."
            case .long:
                return "مثال (طويل): اهتزاز متكرر لمدة ١٠ ثوانٍ."
            case .flash:
                return "مثال (فلاش): تشغيل فلاش الكاميرا الخلفية كتنبيه ضوئي."
            }
        }
    }

    enum AppearanceMode: String, CaseIterable, Identifiable {
        case light = "فاتح"
        case dark = "داكن"

        var id: String { rawValue }

        var colorScheme: ColorScheme {
            self == .dark ? .dark : .light
        }

        var iconName: String {
            self == .dark ? "moon.fill" : "sun.max.fill"
        }
    }

    private let defaultName = "سارة"

    @State private var name: String = "سارة"
    @State private var selectedAlert: AlertType = .short
    @State private var selectedAppearance: AppearanceMode = .light
    @State private var textSizeDelta: Double = 0
    @State private var alertTask: Task<Void, Never>?
    @State private var alertStatusText: String?

    @AppStorage("saved_name_ar_only") private var savedName: String = "سارة"
    @AppStorage("saved_alert_type_ar_only") private var savedAlertRaw: String = AlertType.short.rawValue
    @AppStorage("saved_appearance_mode_ar_only") private var savedAppearanceRaw: String = AppearanceMode.light.rawValue
    @AppStorage("saved_text_size_delta_ar_only") private var savedTextSizeDelta: Double = 0

    @State private var showSavedToast = false
    @State private var navigateToSecondPage = false

    private var pageBackground: Color {
        selectedAppearance == .dark ? Color(hex: "14121A") : Color(hex: "F6F5F3")
    }

    private var cardBackground: Color {
        selectedAppearance == .dark ? Color(hex: "1F1C28") : Color(hex: "FFFFFF")
    }

    private var inputBackground: Color {
        selectedAppearance == .dark ? Color(hex: "17141F") : Color(hex: "FFFFFF")
    }

    private var primaryTextColor: Color {
        selectedAppearance == .dark ? Color(hex: "F2EFF8") : Color(hex: "292630")
    }

    private let primaryPurple = Color(hex: "5E438E")

    private var lightLavender: Color {
        selectedAppearance == .dark ? Color(hex: "3A3452") : Color(hex: "D8D4EC")
    }

    private var unselectedButtonColor: Color {
        selectedAppearance == .dark ? Color(hex: "2C273D") : Color(hex: "D8D4EC").opacity(0.62)
    }

    private let borderPurple = Color(hex: "6E439B")

    private var placeholderUIColor: UIColor {
        selectedAppearance == .dark
            ? UIColor(red: 0.66, green: 0.64, blue: 0.72, alpha: 1.0)
            : UIColor(red: 0.56, green: 0.55, blue: 0.60, alpha: 1.0)
    }

    private var inputTextUIColor: UIColor {
        selectedAppearance == .dark
            ? UIColor(red: 0.95, green: 0.94, blue: 0.97, alpha: 1.0)
            : UIColor(red: 0.16, green: 0.15, blue: 0.19, alpha: 1.0)
    }

    private func sfProFont(size: CGFloat, weight: Font.Weight = .regular) -> Font {
        let adjustedSize = max(11, size + CGFloat(textSizeDelta))
        return .system(size: adjustedSize, weight: weight, design: .default)
    }

    private func fixedIconFont(size: CGFloat, weight: Font.Weight = .medium) -> Font {
        .system(size: size, weight: weight, design: .default)
    }

    var body: some View {
        NavigationStack {
            ZStack {
                pageBackground
                    .ignoresSafeArea()

                VStack(spacing: 18) {
                    headerView

                    ScrollView(showsIndicators: false) {
                        VStack(spacing: 16) {
                            nameCard
                            alertTypeCard
                            appearanceCard
                            fontSizeCard
                        }
                        .padding(.horizontal, 18)
                        .padding(.top, 6)
                    }

                    bottomButtons
                        .padding(.horizontal, 18)
                        .padding(.bottom, 16)
                }

                if showSavedToast {
                    VStack {
                        Text("تم حفظ الإعدادات")
                            .font(sfProFont(size: 15, weight: .semibold))
                            .foregroundStyle(selectedAppearance == .dark ? Color(hex: "ECE9F8") : primaryPurple)
                            .padding(.horizontal, 22)
                            .padding(.vertical, 12)
                            .background(lightLavender, in: Capsule())
                            .shadow(color: .black.opacity(0.12), radius: 8, x: 0, y: 4)
                        Spacer()
                    }
                    .padding(.top, 70)
                    .transition(.opacity)
                }
            }
            .navigationDestination(isPresented: $navigateToSecondPage) {
                SecondView()
            }
            .toolbar(.hidden, for: .navigationBar)
            .onAppear {
                loadSavedValues()
            }
            .onDisappear {
                stopAlerts()
            }
        }
        .preferredColorScheme(selectedAppearance.colorScheme)
    }

    private var headerView: some View {
        HStack {
            Image(systemName: "gearshape.fill")
                .font(fixedIconFont(size: 34, weight: .regular))
                .foregroundStyle(primaryPurple)

            Spacer()

            Text("الإعدادات")
                .font(sfProFont(size: 32, weight: .bold))
                .foregroundStyle(primaryTextColor)

            Spacer()

            Button {
                hideKeyboard()
                stopAlerts()
                navigateToSecondPage = true
            } label: {
                Image(systemName: "chevron.right")
                    .font(fixedIconFont(size: 22, weight: .medium))
                    .foregroundStyle(primaryTextColor)
                    .frame(width: 40, height: 40)
                    .contentShape(Rectangle())
            }
            .buttonStyle(InstantPressStyle())
        }
        .padding(.horizontal, 18)
        .padding(.top, 14)
    }

    private var nameCard: some View {
        VStack(alignment: .trailing, spacing: 12) {
            HStack(spacing: 8) {
                Text("الاسم")
                    .font(sfProFont(size: 21, weight: .medium))
                    .foregroundStyle(primaryTextColor)

                Image(systemName: "person")
                    .font(fixedIconFont(size: 19, weight: .medium))
                    .foregroundStyle(primaryPurple)
            }
            .frame(maxWidth: .infinity, alignment: .trailing)

            HStack(spacing: 8) {
                if !name.isEmpty {
                    Button {
                        name = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(fixedIconFont(size: 17))
                            .foregroundStyle(Color(placeholderUIColor))
                    }
                    .buttonStyle(InstantPressStyle())
                }

                RTLTextField(
                    text: $name,
                    placeholder: "اكتب اسمك",
                    fontSize: max(12, 18 + CGFloat(textSizeDelta)),
                    textColor: inputTextUIColor,
                    placeholderColor: placeholderUIColor
                )
                .frame(height: 28)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background(inputBackground)
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(borderPurple.opacity(0.75), lineWidth: 1.2)
            )
        }
        .cardStyle(background: cardBackground)
    }

    private var alertTypeCard: some View {
        VStack(alignment: .trailing, spacing: 14) {
            HStack(spacing: 8) {
                Text("نوع التنبيه")
                    .font(sfProFont(size: 21, weight: .medium))
                    .foregroundStyle(primaryTextColor)

                Image(systemName: "sun.max")
                    .font(fixedIconFont(size: 19, weight: .medium))
                    .foregroundStyle(primaryPurple)
            }
            .frame(maxWidth: .infinity, alignment: .trailing)

            HStack(spacing: 14) {
                ForEach([AlertType.long, .short, .flash]) { type in
                    let isSelected = selectedAlert == type

                    Button {
                        selectedAlert = type
                        triggerAlertPreview(for: type)
                    } label: {
                        VStack(spacing: 14) {
                            Text(type.rawValue)
                                .font(sfProFont(size: 18, weight: .medium))
                                .foregroundStyle(primaryTextColor)

                            Image(systemName: type.iconName)
                                .font(fixedIconFont(size: 24, weight: .regular))
                                .foregroundStyle(primaryPurple)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 18)
                        .background(
                            RoundedRectangle(cornerRadius: 16)
                                .fill(isSelected ? lightLavender : unselectedButtonColor)
                        )
                    }
                    .buttonStyle(InstantPressStyle())
                }
            }

            Text(selectedAlert.exampleText)
                .font(sfProFont(size: 14, weight: .regular))
                .foregroundStyle(primaryTextColor.opacity(0.8))
                .frame(maxWidth: .infinity, alignment: .trailing)

            if let alertStatusText {
                Text(alertStatusText)
                    .font(sfProFont(size: 13, weight: .medium))
                    .foregroundStyle(primaryPurple)
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
        }
        .cardStyle(background: cardBackground)
    }

    // المظهر: لايت مود (فاتح) يمين، دارك مود (داكن) يسار
    private var appearanceCard: some View {
        VStack(alignment: .trailing, spacing: 16) {
            HStack(spacing: 8) {
                Text("المظهر")
                    .font(sfProFont(size: 21, weight: .medium))
                    .foregroundStyle(primaryTextColor)

                Image(systemName: "circle.lefthalf.filled")
                    .font(fixedIconFont(size: 19, weight: .medium))
                    .foregroundStyle(primaryPurple)
            }
            .frame(maxWidth: .infinity, alignment: .trailing)

            HStack(spacing: 14) {
                ForEach([AppearanceMode.light, .dark]) { mode in
                    let isSelected = selectedAppearance == mode

                    Button {
                        selectedAppearance = mode
                    } label: {
                        HStack(spacing: 8) {
                            Text(mode.rawValue)
                                .font(sfProFont(size: 15, weight: .medium))
                                .foregroundStyle(primaryTextColor)
                                .lineLimit(1)
                                .minimumScaleFactor(0.85)

                            Image(systemName: mode.iconName)
                                .font(fixedIconFont(size: 18, weight: .regular))
                                .foregroundStyle(primaryPurple)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .padding(.horizontal, 8)
                        .background(
                            RoundedRectangle(cornerRadius: 14)
                                .fill(isSelected ? lightLavender : unselectedButtonColor)
                        )
                    }
                    .buttonStyle(InstantPressStyle())
                }
            }
        }
        .cardStyle(background: cardBackground)
    }

    private var fontSizeCard: some View {
        VStack(alignment: .trailing, spacing: 16) {
            HStack(spacing: 8) {
                Text("حجم الخط")
                    .font(sfProFont(size: 21, weight: .medium))
                    .foregroundStyle(primaryTextColor)

                Text("AA")
                    .font(sfProFont(size: 16, weight: .semibold))
                    .foregroundStyle(primaryPurple)
            }
            .frame(maxWidth: .infinity, alignment: .trailing)

            HStack(spacing: 12) {
                Text("ص")
                    .font(sfProFont(size: 16, weight: .medium))
                    .foregroundStyle(primaryTextColor.opacity(0.8))

                Slider(value: $textSizeDelta, in: -2...6, step: 1)
                    .tint(primaryPurple)

                Text("ص")
                    .font(sfProFont(size: 26, weight: .medium))
                    .foregroundStyle(primaryTextColor)
            }
        }
        .cardStyle(background: cardBackground)
    }

    private var bottomButtons: some View {
        HStack(spacing: 18) {
            Button {
                hideKeyboard()
                stopAlerts()
                revertChanges()
                navigateToSecondPage = true
            } label: {
                Text("إلغاء")
                    .font(sfProFont(size: 20, weight: .medium))
                    .foregroundStyle(primaryTextColor)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(cardBackground, in: RoundedRectangle(cornerRadius: 12))
                    .shadow(color: .black.opacity(0.10), radius: 6, x: 0, y: 3)
            }
            .buttonStyle(InstantPressStyle())

            Button {
                hideKeyboard()
                saveChanges()
            } label: {
                Text("حفظ")
                    .font(sfProFont(size: 20, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(primaryPurple, in: RoundedRectangle(cornerRadius: 12))
                    .shadow(color: primaryPurple.opacity(0.28), radius: 6, x: 0, y: 3)
            }
            .buttonStyle(InstantPressStyle())
        }
    }

    private func loadSavedValues() {
        name = savedName.isEmpty ? defaultName : savedName
        selectedAlert = AlertType(rawValue: savedAlertRaw) ?? .short
        selectedAppearance = AppearanceMode(rawValue: savedAppearanceRaw) ?? .light
        textSizeDelta = savedTextSizeDelta
    }

    private func revertChanges() {
        loadSavedValues()
    }

    private func saveChanges() {
        let cleaned = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let finalName = cleaned.isEmpty ? defaultName : cleaned
        savedName = finalName
        name = finalName
        savedAlertRaw = selectedAlert.rawValue
        savedAppearanceRaw = selectedAppearance.rawValue
        savedTextSizeDelta = textSizeDelta

        showSavedToast = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            showSavedToast = false
        }
    }

    private func stopAlerts() {
        alertTask?.cancel()
        alertTask = nil
        setTorch(on: false)
        alertStatusText = nil
    }

    private func triggerAlertPreview(for type: AlertType) {
        stopAlerts()

        switch type {
        case .short:
            alertStatusText = "جاري الاهتزاز القصير (٣ ثوانٍ)..."
            runVibration(duration: 3.0)
        case .long:
            alertStatusText = "جاري الاهتزاز الطويل (١٠ ثوانٍ)..."
            runVibration(duration: 10.0)
        case .flash:
            if setTorch(on: true) {
                alertStatusText = "تم تشغيل الفلاش."
                alertTask = Task {
                    try? await Task.sleep(nanoseconds: 3_000_000_000)
                    guard !Task.isCancelled else { return }
                    await MainActor.run {
                        setTorch(on: false)
                        alertStatusText = nil
                    }
                }
            } else {
                alertStatusText = "الفلاش غير متوفر على هذا الجهاز أو المحاكي."
            }
        }
    }

    private func runVibration(duration: TimeInterval) {
        let impact = UIImpactFeedbackGenerator(style: .heavy)
        impact.prepare()

        alertTask = Task {
            let endDate = Date().addingTimeInterval(duration)
            while !Task.isCancelled && Date() < endDate {
                await MainActor.run {
                    impact.impactOccurred(intensity: 1.0)
                    AudioServicesPlaySystemSound(kSystemSoundID_Vibrate)
                }
                try? await Task.sleep(nanoseconds: 650_000_000)
            }
            await MainActor.run {
                alertStatusText = nil
            }
        }
    }

    @discardableResult
    private func setTorch(on: Bool) -> Bool {
        guard let device = AVCaptureDevice.default(for: .video), device.hasTorch else {
            return false
        }
        do {
            try device.lockForConfiguration()
            if on {
                try device.setTorchModeOn(level: AVCaptureDevice.maxAvailableTorchLevel)
            } else {
                device.torchMode = .off
            }
            device.unlockForConfiguration()
            return true
        } catch {
            return false
        }
    }

    private func hideKeyboard() {
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }
}

private struct RTLTextField: UIViewRepresentable {
    @Binding var text: String
    let placeholder: String
    let fontSize: CGFloat
    let textColor: UIColor
    let placeholderColor: UIColor

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeUIView(context: Context) -> UITextField {
        let field = UITextField()
        field.delegate = context.coordinator
        field.semanticContentAttribute = .forceRightToLeft
        field.textAlignment = .right
        field.returnKeyType = .done
        field.borderStyle = .none
        field.backgroundColor = .clear
        field.addTarget(context.coordinator, action: #selector(Coordinator.textChanged(_:)), for: .editingChanged)
        return field
    }

    func updateUIView(_ uiView: UITextField, context: Context) {
        if uiView.text != text {
            uiView.text = text
        }
        let font = UIFont.systemFont(ofSize: fontSize, weight: .regular)
        uiView.font = font
        uiView.textColor = textColor
        uiView.textAlignment = .right
        uiView.semanticContentAttribute = .forceRightToLeft
        uiView.attributedPlaceholder = NSAttributedString(
            string: placeholder,
            attributes: [
                .foregroundColor: placeholderColor,
                .font: font
            ]
        )
    }

    final class Coordinator: NSObject, UITextFieldDelegate {
        private let parent: RTLTextField

        init(_ parent: RTLTextField) {
            self.parent = parent
        }

        @objc func textChanged(_ sender: UITextField) {
            parent.text = sender.text ?? ""
        }

        func textFieldShouldReturn(_ textField: UITextField) -> Bool {
            textField.resignFirstResponder()
            return true
        }
    }
}

struct SecondView: View {
    @AppStorage("saved_name_ar_only") private var savedName: String = "سارة"
    @AppStorage("saved_alert_type_ar_only") private var savedAlertRaw: String = "قصير"
    @AppStorage("saved_appearance_mode_ar_only") private var savedAppearanceRaw: String = "لايت مود (فاتح)"
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 16) {
            Text("الصفحة الثانية")
                .font(.system(.title, design: .default).bold())

            Text("الاسم المحفوظ: \(savedName)")
            Text("نوع التنبيه: \(savedAlertRaw)")
            Text("المظهر: \(savedAppearanceRaw)")

            Button("رجوع للإعدادات") {
                dismiss()
            }
            .buttonStyle(.borderedProminent)
        }
    }
}

private struct InstantPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.92 : 1.0)
    }
}

private extension View {
    func cardStyle(background: Color) -> some View {
        self
            .padding(18)
            .background(background, in: RoundedRectangle(cornerRadius: 24))
            .shadow(color: .black.opacity(0.08), radius: 12, x: 0, y: 6)
    }
}

private extension Color {
    init(hex: String) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&int)
        let r = Double((int >> 16) & 0xFF) / 255.0
        let g = Double((int >> 8) & 0xFF) / 255.0
        let b = Double(int & 0xFF) / 255.0
        self.init(red: r, green: g, blue: b)
    }
}

#Preview {
    ContentView()
}
