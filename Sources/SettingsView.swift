import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var session: Session
    @Environment(\.dismiss) private var dismiss

    @State private var busy = false

    private var appVersion: String {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "\(version) (\(build))"
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    serverCard
                    expiryCard
                    actionsCard
                    helpCard
                    aboutCard
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
            }
            .background(Theme.bg.ignoresSafeArea())
            .navigationTitle("الإعدادات")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("تم") { dismiss() }
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(Theme.accent)
                }
            }
        }
    }

    private var serverCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 10) {
                SectionLabel(text: "الكمبيوتر المتصل")
                if let api = session.api {
                    row(title: "العنوان", value: api.base, ltr: true)
                }
                if !session.pharmacy.isEmpty {
                    row(title: "الصيدلية", value: session.pharmacy)
                }
                if !session.serverVersion.isEmpty {
                    row(title: "نسخة البرنامج", value: session.serverVersion, ltr: true)
                }
                row(title: "أنواع الوحدات", value: "\(session.units.count) نوع", ltr: true)
            }
        }
    }

    @ViewBuilder
    private var expiryCard: some View {
        if let info = Signing.current {
            Card {
                VStack(alignment: .leading, spacing: 8) {
                    SectionLabel(text: "صلاحية التثبيت")
                    HStack(spacing: 8) {
                        Image(systemName: info.isCritical ? "exclamationmark.triangle.fill" : "checkmark.seal.fill")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundColor(info.isCritical ? Theme.bad : Theme.good)
                        Text(info.remainingText)
                            .font(.system(size: 15, weight: .heavy))
                            .foregroundColor(info.isCritical ? Theme.bad : Theme.ink)
                        Spacer(minLength: 0)
                        Text(info.dateText)
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundColor(Theme.muted)
                            .environment(\.layoutDirection, .leftToRight)
                    }
                    Text(info.hint)
                        .font(.system(size: 12))
                        .foregroundColor(info.isCritical ? Theme.bad : Theme.muted)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(info.source.label)
                        .font(.system(size: 10.5))
                        .foregroundColor(Theme.muted.opacity(0.85))
                }
            }
        }
    }

    private var actionsCard: some View {
        VStack(spacing: 9) {
            Button {
                Task {
                    busy = true
                    await session.refreshInfo()
                    busy = false
                }
            } label: {
                HStack(spacing: 6) {
                    if busy {
                        ProgressView()
                            .progressViewStyle(CircularProgressViewStyle(tint: Theme.accent))
                    } else {
                        Image(systemName: "arrow.triangle.2.circlepath")
                            .font(.system(size: 14, weight: .bold))
                    }
                    Text("تحديث بيانات الكمبيوتر")
                }
            }
            .buttonStyle(GhostButtonStyle())
            .disabled(busy)

            Button {
                session.disconnect()
                dismiss()
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "rectangle.portrait.and.arrow.right")
                        .font(.system(size: 14, weight: .bold))
                    Text("تغيير الكمبيوتر")
                }
            }
            .buttonStyle(SoftButtonStyle())
        }
    }

    private var helpCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 8) {
                SectionLabel(text: "لو حصلت مشكلة")
                Text("• «مش قادر أوصل للكمبيوتر»: اتأكد إن البرنامج مفتوح وسيرفر الموبايل متشغّل، وإنك على نفس الواي فاي. جرّب تقفل الواي فاي وتفتحه تاني.\n• «كود الدخول غلط»: الكود اللي في نافذة «الموبايل» جوه البرنامج، أو امسح الـ QR من جديد.\n• أول مرة بيسأل عن «الشبكة المحلية»: لازم تختار السماح، من غيره التطبيق مش هيقدر يوصل للكمبيوتر.\n• بره شبكة الصيدلية: نفس التطبيق بيشتغل لو الكمبيوتر والموبايل على Tailscale، والعنوان بيبقى عنوان الـ Tailscale.")
                    .font(.system(size: 12.5))
                    .foregroundColor(Theme.muted)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var aboutCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 6) {
                SectionLabel(text: "عن التطبيق")
                row(title: "الإصدار", value: appVersion, ltr: true)
                Text("فاتورة بيقرا فواتير Fly اللي عليها ملاحظة، ويعملها فاتورة General على الكمبيوتر ويطبعها على طابعة الصيدلية. الطباعة نفسها بتتنفّذ على الكمبيوتر.")
                    .font(.system(size: 12))
                    .foregroundColor(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 2)
            }
        }
    }

    private func row(title: String, value: String, ltr: Bool = false) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Text(title)
                .font(.system(size: 12.5, weight: .semibold))
                .foregroundColor(Theme.muted)
            Spacer(minLength: 6)
            Text(value)
                .font(.system(size: 12.5, weight: .bold))
                .foregroundColor(Theme.ink)
                .multilineTextAlignment(.trailing)
                .environment(\.layoutDirection, ltr ? .leftToRight : .rightToLeft)
        }
    }
}
