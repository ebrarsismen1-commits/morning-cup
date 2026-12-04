import SwiftUI
import UIKit

/// Profil'deki sabah hatırlatması: aç/kapa ve saat. İzin ilk açılışta istenir.
struct ReminderSection: View {
    @Environment(AppModel.self) private var model
    @Environment(\.openURL) private var openURL
    @State private var isWorking = false

    var body: some View {
        let reminders = model.reminders

        VStack(alignment: .leading, spacing: 12) {
            SectionHeading(String(localized: "Sabah hatırlatması"))
                .padding(.bottom, 4)

            VStack(alignment: .leading, spacing: 16) {
                Toggle(isOn: enabledBinding) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Her sabah hatırlat")
                            .font(.ui(17, weight: .semibold, relativeTo: .headline))
                        Text(detail)
                            .font(.ui(15, relativeTo: .subheadline))
                            .foregroundStyle(Palette.coffeeSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .tint(Palette.rose)
                .disabled(isWorking)

                if isActive {
                    DatePicker("Saat", selection: timeBinding, displayedComponents: .hourAndMinute)
                        .font(.ui(17, relativeTo: .body))
                }

                if reminders.authorization == .denied {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Bildirimlere izin verilmemiş. Hatırlatma için Ayarlar'dan Morning Cup bildirimlerini aç.")
                            .font(.ui(15, relativeTo: .subheadline))
                            .fixedSize(horizontal: false, vertical: true)
                        Button("Ayarları aç") {
                            if let url = URL(string: UIApplication.openNotificationSettingsURLString) { openURL(url) }
                        }
                        .font(.ui(15, weight: .medium, relativeTo: .subheadline))
                        .foregroundStyle(Palette.rose)
                        .frame(minHeight: 44)
                    }
                }
            }
            .foregroundStyle(Palette.coffee)
            .padding(20)
            .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Palette.beige))
        }
        .task { await model.refreshReminders() }
    }

    private var isActive: Bool {
        model.reminders.isEnabled && model.reminders.authorization != .denied
    }

    private var detail: String {
        isActive
            ? String(localized: "Her sabah saat \(model.reminders.timeText). Sayısını bitirdiğin günler ve ücretsiz hakkının bittiği haftalar atlanır.")
            : String(localized: "Sayın hazır olduğunda kısa bir bildirim. Saati sen seçersin.")
    }

    private var enabledBinding: Binding<Bool> {
        Binding(
            get: { isActive },
            set: { isOn in
                isWorking = true
                Task {
                    if isOn { await model.enableReminder() } else { await model.disableReminder() }
                    isWorking = false
                }
            }
        )
    }

    private var timeBinding: Binding<Date> {
        Binding(
            get: { model.reminders.date(on: .now) },
            set: { date in Task { await model.setReminderTime(date) } }
        )
    }
}

/// Sayının sonunda bir kez: yarın sabah hatırlatalım mı?
struct ReminderOfferCard: View {
    @Environment(AppModel.self) private var model
    @State private var isWorking = false
    @State private var result: String?
    @State private var isDismissed = false
    /// Kart kaybolduktan sonra çağrılır; sayı sonu ekranı yerine kendi kartını gösterir.
    var onFinished: () -> Void = {}

    var body: some View {
        if !isDismissed {
            card
                .transition(.opacity)
        }
    }

    /// Cevap verilince soru kalkar, kısa bir onay görünür ve kart birkaç saniye sonra kaybolur.
    private func answer(_ text: String) {
        withAnimation { result = text }
        Task {
            try? await Task.sleep(for: .seconds(3))
            withAnimation(.easeOut(duration: 0.4)) { isDismissed = true }
            onFinished()
        }
    }

    private var card: some View {
        VStack(spacing: 14) {
            if result == nil {
                Text("Yarın sabah hatırlatalım mı?")
                    .displayFont(26, relativeTo: .title3)
                    .multilineTextAlignment(.center)
            }
            if let result {
                Text(result)
                    .font(.ui(15, relativeTo: .subheadline))
                    .foregroundStyle(Palette.coffee)
                    .multilineTextAlignment(.center)
            } else {
                Text("Her sabah \(model.reminders.timeText) civarı kısa bir bildirim. Saati Profil'den değiştirebilirsin.")
                    .font(.ui(15, relativeTo: .subheadline))
                    .foregroundStyle(Palette.coffee)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 10) {
                    Button("Hatırlat") {
                        isWorking = true
                        Task {
                            let isOn = await model.enableReminder()
                            isWorking = false
                            answer(isOn
                                ? String(localized: "Tamam, yarın sabah görüşürüz.")
                                : String(localized: "Bildirim izni verilmedi. İstersen Profil'den açabilirsin."))
                        }
                    }
                    .font(.ui(15, weight: .medium, relativeTo: .subheadline))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 24)
                    .frame(minHeight: 44)
                    .background(Capsule().fill(Palette.rose))
                    .buttonStyle(.pressable)

                    Button("Şimdi değil") {
                        model.reminders.wasOffered = true
                        answer(String(localized: "Peki. Profil'den istediğin zaman açabilirsin."))
                    }
                    .font(.ui(15, weight: .medium, relativeTo: .subheadline))
                    .foregroundStyle(Palette.rose)
                    .padding(.horizontal, 20)
                    .frame(minHeight: 44)
                    .background(Capsule().fill(Palette.powder))
                    .buttonStyle(.pressable)
                }
                .disabled(isWorking)
            }
        }
        .padding(22)
        .frame(maxWidth: .infinity)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Palette.beige))
    }
}
