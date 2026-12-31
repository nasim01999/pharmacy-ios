import SwiftUI

/// «فشل القراءة»: السطور اللي ماتحوّلتش دلوقتي، وتحتها المحفوظة اللي اتشالت بالـ X
struct FailuresScreen: View {
    @EnvironmentObject var session: Session
    @EnvironmentObject var today: TodayStore
    @Environment(\.dismiss) private var dismiss

    private var currentCount: Int {
        today.visibleProblems.count + today.visibleUnknown.count
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 11) {
                    if let archiveError = today.archiveError {
                        Banner(kind: .bad, text: archiveError)
                    }
                    if currentCount == 0 && today.archived.isEmpty {
                        EmptyCard(icon: "archivebox", title: "مفيش فشل محفوظ")
                    }
                    if currentCount > 0 {
                        header("متحولتش (\(currentCount))", color: Theme.bad)
                        ForEach(today.visibleProblems) { problem in
                            currentCard(problem)
                        }
                        ForEach(today.visibleUnknown) { file in
                            unknownCard(file)
                        }
                    }
                    if !today.archived.isEmpty {
                        header("المحفوظة (\(today.archived.count))", color: Theme.muted)
                        ForEach(today.archived) { failure in
                            archivedCard(failure)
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

    private func header(_ text: String, color: Color) -> some View {
        Text(text)
            .font(.system(size: 11.5, weight: .bold))
            .foregroundColor(color)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 2)
    }

    /// سطر لسه ماتحوّلش: السبب زي ما السيرفر بيقوله، وإعادة المحاولة، وشيله للأرشيف
    private func currentCard(_ problem: TodayProblem) -> some View {
        Card(padding: 12) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 7) {
                    Image(systemName: "doc.text.magnifyingglass")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(Theme.warn)
                    Text(problem.file.isEmpty ? "ملف" : problem.file)
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(Theme.ink)
                        .lineLimit(2)
                    Spacer(minLength: 0)
                    Button {
                        Haptic.tap()
                        Task { await today.archive(problem, api: session.api) }
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 9, weight: .heavy))
                            .foregroundColor(Theme.muted)
                            .frame(width: 18, height: 18)
                            .background(Theme.soft)
                            .clipShape(Circle())
                    }
                    .buttonStyle(.plain)
                }
                if !problem.company.isEmpty {
                    Text(problem.company)
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundColor(Theme.muted)
                }
                if !problem.reason.isEmpty {
                    Text(problem.reason)
                        .font(.system(size: 12))
                        .foregroundColor(Theme.bad)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if !problem.time.isEmpty {
                    Text(Format.shortTime(problem.time))
                        .font(.system(size: 10.5))
                        .foregroundColor(Theme.muted)
                }
                if problem.canRetryNow {
                    Button {
                        Haptic.tap()
                        Task { await today.retry(problem, api: session.api) }
                    } label: {
                        HStack(spacing: 6) {
                            if today.retrying == problem.file {
                                ProgressView()
                                    .progressViewStyle(CircularProgressViewStyle(tint: Theme.ink))
                            } else {
                                Image(systemName: "arrow.clockwise")
                                    .font(.system(size: 12, weight: .bold))
                            }
                            Text(today.retrying == problem.file ? "بيجرّب..." : "جرّب تاني")
                        }
                    }
                    .buttonStyle(SoftButtonStyle())
                    .disabled(!today.retrying.isEmpty)
                }
            }
        }
    }

    private func unknownCard(_ file: TodayUnknown) -> some View {
        Card(padding: 12) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 7) {
                    Image(systemName: "questionmark.folder.fill")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(Theme.muted)
                    Text(file.file.isEmpty ? "ملف" : file.file)
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(Theme.ink)
                        .lineLimit(2)
                    Spacer(minLength: 0)
                    Button {
                        Haptic.tap()
                        Task { await today.archiveUnknown(file, api: session.api) }
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 9, weight: .heavy))
                            .foregroundColor(Theme.muted)
                            .frame(width: 18, height: 18)
                            .background(Theme.soft)
                            .clipShape(Circle())
                    }
                    .buttonStyle(.plain)
                }
                Text("ملف مش معروف")
                    .font(.system(size: 11.5))
                    .foregroundColor(Theme.muted)
                if !file.time.isEmpty {
                    Text(Format.shortTime(file.time))
                        .font(.system(size: 10.5))
                        .foregroundColor(Theme.muted)
                }
            }
        }
    }

    private func archivedCard(_ failure: ArchivedFailure) -> some View {
        Card(padding: 12) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 7) {
                    Image(systemName: "archivebox")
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
