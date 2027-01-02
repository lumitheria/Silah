import SwiftUI

struct SettingsView: View {
    let isStorageTemporary: Bool

    @Environment(QueueViewModel.self) private var queue
    @Environment(RootViewModel.self) private var root
    @Environment(AppSettings.self) private var settings
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.openURL) private var openURL
    @State private var viewModel = SettingsViewModel()

    init(isStorageTemporary: Bool) {
        self.isStorageTemporary = isStorageTemporary
    }

    var body: some View {
        @Bindable var settings = settings
        ScrollView {
            VStack(spacing: 28) {
                PageHeader(title: "Settings", symbol: "gearshape.fill", onBack: cancel)
                nameCard(name: $settings.name)
                alertCard
                textSizeCard
                appearanceCard
                languageCard
                ButtonPair {
                    Button("Save", action: save)
                        .buttonStyle(.app(.strong))
                    Button("Cancel", action: cancel)
                        .buttonStyle(.app(.plain))
                }
                .padding(.top, 12)
                if isStorageTemporary {
                    Note(text: "Your data couldn't be opened, so names and cards won't be saved this time.")
                }
                Text("Speech is processed on your iPhone. Audio is never saved.")
                    .font(.footnote)
                    .foregroundStyle(Theme.secondaryText)
                    .multilineTextAlignment(.center)
                Label {
                    Text(verbatim: settings.language.isArabic
                         ? "صِلة يدعم Apple Watch، وتوصلك التنبيهات على ساعتك"
                         : "Silah works with Apple Watch and alerts you on your wrist")
                } icon: {
                    Image(systemName: "applewatch")
                }
                .font(.footnote)
                .foregroundStyle(Theme.secondaryText)
            }
            .padding(20)
        }
        .scrollDismissesKeyboard(.interactively)
        .background { PageBackground() }
        .onAppear { viewModel.begin(settings) }
        .onDisappear { queue.stopAlertExample() }
    }

    private func nameCard(name: Binding<String>) -> some View {
        Card(title: "Name", symbol: "person") {
            AppTextField(title: "Name", prompt: "Sara", text: name, showsClear: true)
                .textContentType(.givenName)
            Text("We use it to know when you're called.")
                .font(.footnote)
                .foregroundStyle(Theme.secondaryText)
        }
    }

    private var alertCard: some View {
        Card(title: "Alert type", symbol: "lightbulb.max") {
            let layout = typeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(spacing: 12))
                : AnyLayout(HStackLayout(spacing: 16))
            layout {
                ForEach(AlertStyle.allCases) { style in
                    Button {
                        settings.alertStyle = style
                        queue.playAlertExample(style)
                    } label: {
                        VStack(spacing: 10) {
                            Text(style.title).font(.title3).lineLimit(1).minimumScaleFactor(0.6)
                            Image(systemName: style.symbol).font(.system(size: 24))
                        }
                        .frame(maxWidth: .infinity, minHeight: 92)
                    }
                    .buttonStyle(TileButtonStyle(isSelected: settings.alertStyle == style))
                    .accessibilityLabel(Text(style.title))
                }
            }
            Text(settings.alertStyle.explanation)
                .font(.footnote)
                .foregroundStyle(Theme.secondaryText)
            if settings.alertStyle == .flash {
                ledFlashTip
            }
            Text("Tap a type to try it.")
                .font(.footnote)
                .foregroundStyle(Theme.secondaryText)
        }
    }

    private var strengthSlider: some View {
        @Bindable var settings = settings
        return VStack(alignment: .leading, spacing: 6) {
            Text("Vibration strength")
                .font(.body)
                .foregroundStyle(Theme.text)
                .accessibilityHidden(true)
            Slider(value: $settings.vibrationStrength, in: 0.2...1, step: 0.1) {
                Text("Vibration strength")
            } onEditingChanged: { isEditing in
                if !isEditing { queue.playAlertExample(settings.alertStyle) }
            }
            .tint(Theme.brand)
        }
    }

    private var textSizeCard: some View {
        Card(title: "Text size", symbol: "textformat.size") {
            Slider(
                value: Binding(get: { Double(settings.textSizeStep) }, set: { settings.textSizeStep = Int($0.rounded()) }),
                in: Double(AppSettings.textSizeSteps.lowerBound)...Double(AppSettings.textSizeSteps.upperBound),
                step: 1
            ) {
                Text("Text size")
            } minimumValueLabel: {
                Text("A").font(.system(size: 16)).accessibilityHidden(true)
            } maximumValueLabel: {
                Text("A").font(.system(size: 30)).accessibilityHidden(true)
            }
            .foregroundStyle(Theme.text)
            .tint(Theme.brand)
            .accessibilityValue(Text("Step \(settings.textSizeStep - AppSettings.textSizeSteps.lowerBound + 1) of \(AppSettings.textSizeSteps.count)"))
        }
    }

    /// Shows what is in use now, even while it still follows the iPhone.
    private var appearanceCard: some View {
        let selection = Binding<AppAppearance>(
            get: { settings.appearance == .system ? (colorScheme == .dark ? .dark : .light) : settings.appearance },
            set: { settings.appearance = $0 }
        )
        return Card(title: "Appearance", symbol: "circle.lefthalf.filled") {
            ChoiceRow(options: AppAppearance.choices, selection: selection) { Text($0.title) }
        }
    }

    private var languageCard: some View {
        let selection = Binding<AppLanguage>(
            get: { settings.language.isArabic ? .arabic : .english },
            set: { settings.language = $0 }
        )
        return Card(title: "Language", symbol: "globe") {
            ChoiceRow(options: AppLanguage.choices, selection: selection) { $0.label }
        }
    }
    /// iOS ما يسمح بالفلاش والجوال مقفل، فنوجّه اليوزر لميزة أبل «وميض LED للتنبيهات»
    private var ledFlashTip: some View {
        let isArabic = settings.language.isArabic
        return VStack(alignment: .leading, spacing: 10) {
            Label {
                Text(verbatim: isArabic ? "عشان يوصلك الفلاش والجوال مقفل" : "Get the flash while your iPhone is locked")
                    .font(.subheadline.weight(.semibold))
            } icon: {
                Image(systemName: "flashlight.on.fill")
            }
            .foregroundStyle(Theme.text)
            Text(verbatim: isArabic
                 ? "فعّل «وميض LED للتنبيهات» من إعدادات الآيفون:\nتسهيلات الاستخدام ← الصوت والمرئيات ← وميض LED للتنبيهات"
                 : "Turn on “LED Flash for Alerts” in iPhone Settings:\nAccessibility → Audio & Visual → LED Flash for Alerts")
                .font(.footnote)
                .foregroundStyle(Theme.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
            Button {
                if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
            } label: {
                Text(verbatim: isArabic ? "افتح الإعدادات" : "Open Settings")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.onSoftFill)
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .background(Theme.softFill, in: RoundedRectangle(cornerRadius: 12))
            }
            .buttonStyle(.plain)
        }
        .padding(14)
        .background(Theme.softFill.opacity(0.35), in: RoundedRectangle(cornerRadius: 16))
    }
    private func save() {
        viewModel.save(settings)
        root.showSaved()
        dismiss()
    }

    private func cancel() {
        viewModel.cancel(settings)
        dismiss()
    }
}
