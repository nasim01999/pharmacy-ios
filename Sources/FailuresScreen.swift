import SwiftUI

/// أرشيف «فشل القراءة»: الفشل اللي اتشال بالـ X بيتحفظ هنا ويتقرا بعدين
struct FailuresScreen: View {
    @EnvironmentObject var session: Session
    @EnvironmentObject var today: TodayStore
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 11) {
                    if today.archived.isEmpty {
                        EmptyCard(icon: "archivebox", title: "مفيش فشل محفوظ")
                    } else {
                        Text("\(today.archived.count) فشل محفوظ")
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundColor(Theme.muted)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 2)
                        ForEach(today.archived) { failure in
                            card(failure)
                        }
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
            }
            .background(Theme.bg.ignoresSafeArea())
            .navigationTitle("فشل القراءة")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("تم") { dismiss() }
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(Theme.accent)
                }
            }
            .task {
                await today.loadArchive(api: session.api)
            }
            .refreshable {
                await today.loadArchive(api: session.api)
            }
        }
    }

    private func card(_ failure: ArchivedFailure) -> some View {
        Card(padding: 12) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 7) {
                    Image(systemName: "doc.text.magnifyingglass")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(Theme.warn)
                    Text(failure.file.isEmpty ? "ملف" : failure.file)
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(Theme.ink)
                        .lineLimit(2)
                    Spacer(minLength: 0)
                }
                if !failure.company.isEmpty {
                    Text(failure.company)
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundColor(Theme.muted)
                }
                if !failure.reason.isEmpty {
                    Text(failure.reason)
                        .font(.system(size: 12))
                        .foregroundColor(Theme.bad)
                        .fixedSize(horizontal: false, vertical: true)
                }
                HStack(spacing: 8) {
                    if !failure.time.isEmpty {
                        Text(Format.shortTime(failure.time))
                            .font(.system(size: 10.5))
                            .foregroundColor(Theme.muted)
                    }
                    if !failure.path.isEmpty {
                        Text(failure.path)
                            .font(.system(size: 10.5))
                            .foregroundColor(Theme.muted)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                }
                Button {
                    Haptic.tap()
                    Task { await today.restore(failure, api: session.api) }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "arrow.uturn.backward")
                            .font(.system(size: 12, weight: .bold))
                        Text("رجّعه لليوم")
                    }
                }
                .buttonStyle(SoftButtonStyle())
            }
        }
    }
}
