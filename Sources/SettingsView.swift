import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var session: Session
    @Environment(\.dismiss) private var dismiss

    @State private var busy = false

    private var appVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    serverCard
                    actionsCard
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
                            .progressViewStyle(CircularProgressViewStyle(tint: Theme.ink))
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

    private var aboutCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 6) {
                SectionLabel(text: "عن التطبيق")
                row(title: "الإصدار", value: appVersion, ltr: true)
                row(title: "الأقسام المسموحة", value: allowedSections)
            }
        }
    }

    /// الأقسام اللي الكمبيوتر سامح بيها للجهاز ده (السجل دايمًا)
    private var allowedSections: String {
        var parts: [String] = []
        if session.allow.today { parts.append("اليوم") }
        if session.allow.invoices { parts.append("فواتير") }
        parts.append("السجل")
        return parts.joined(separator: " · ")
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
