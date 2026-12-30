import SwiftUI

// MARK: - بوابة «راجع قبل الطباعة»

/// بتظهر لما السيرفر يرد 409 review_confirm: أسباب المراجعة، ولو وافق بيبعت نفس الطلب بـ confirm: true
struct ReviewGateView: View {
    let gate: ReviewGate
    var onConfirm: () -> Void

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 11) {
                    Card {
                        VStack(alignment: .leading, spacing: 6) {
                            HStack(spacing: 6) {
                                Image(systemName: "exclamationmark.triangle.fill")
                                    .font(.system(size: 13, weight: .bold))
                                    .foregroundColor(Theme.warn)
                                Text("راجع قبل الطباعة")
                                    .font(.system(size: 14.5, weight: .heavy))
                                    .foregroundColor(Theme.ink)
                                Spacer(minLength: 0)
                            }
                            Text("الكمبيوتر لقى حاجات محتاجة مراجعة قبل الطباعة. بص عليها وقرر.")
                                .font(.system(size: 12))
                                .foregroundColor(Theme.muted)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }

                    if gate.reasons.isEmpty {
                        Card(padding: 12) {
                            Text(gate.message.isEmpty ? "الطباعة محتاجة تأكيد." : gate.message)
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundColor(Theme.ink)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    } else {
                        ForEach(Array(gate.reasons.enumerated()), id: \.offset) { _, line in
                            Card(padding: 12) {
                                Text(line)
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundColor(Theme.ink)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
            }
            .background(Theme.bg.ignoresSafeArea())
            .navigationTitle("مراجعة")
            .navigationBarTitleDisplayMode(.inline)
            .safeAreaInset(edge: .bottom) { bar }
        }
    }

    private var bar: some View {
        VStack(spacing: 0) {
            Divider().overlay(Theme.line)
            HStack(spacing: 9) {
                Button {
                    dismiss()
                } label: {
                    Text("رجّع")
                }
                .buttonStyle(SoftButtonStyle())

                Button {
                    dismiss()
                    onConfirm()
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "printer.fill")
                            .font(.system(size: 14, weight: .bold))
                        Text("اطبع برضه")
                    }
                }
                .buttonStyle(PrimaryButtonStyle())
            }
            .padding(.horizontal, 14)
            .padding(.top, 10)
            .padding(.bottom, 6)
        }
        .background(Theme.bg)
    }
}

// MARK: - شاشة المراجعة

/// GET /api/review: الفواتير اللي محتاجة مراجعة، وكل واحدة أسبابها نصوص جاهزة
struct ReviewScreen: View {
    @EnvironmentObject var session: Session
    @Environment(\.dismiss) private var dismiss

    @State private var board: ReviewBoard?
    @State private var error: String?
    @State private var busyNumber: Int?
    @State private var loading = true

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 11) {
                    if let error = error {
                        Banner(kind: .bad, text: error)
                        Button {
                            Task { await load() }
                        } label: {
                            Text("جرّب تاني")
                        }
                        .buttonStyle(SoftButtonStyle())
                    }
                    if loading && board == nil {
                        SkeletonCard(lines: 3)
                        SkeletonCard(lines: 3)
                    } else if let board = board {
                        if board.items.isEmpty {
                            EmptyCard(icon: "checkmark.seal", title: "مفيش حاجة محتاجة مراجعة")
                        } else {
                            Text("\(board.count) فاتورة محتاجة مراجعة")
                                .font(.system(size: 11.5, weight: .semibold))
                                .foregroundColor(Theme.muted)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.horizontal, 2)
                            ForEach(board.items) { item in
                                card(item)
                            }
                        }
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
            }
            .background(Theme.bg.ignoresSafeArea())
            .navigationTitle("مراجعة")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("تم") { dismiss() }
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(Theme.accent)
                }
            }
            .task { await load() }
            .refreshable { await load() }
        }
    }

    private func card(_ item: ReviewItem) -> some View {
        Card(padding: 12) {
            VStack(alignment: .leading, spacing: 7) {
                HStack(spacing: 7) {
                    NumberBadge(text: "#\(item.number)")
                    Text(item.patient.isEmpty ? "بدون اسم" : item.patient)
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(Theme.ink)
                        .lineLimit(1)
                    Spacer(minLength: 0)
                    if !item.total.isEmpty {
                        Text("\(item.total) ج")
                            .font(.system(size: 13, weight: .heavy))
                            .foregroundColor(Theme.accent)
                            .lineLimit(1)
                    }
                }
                if !item.company.isEmpty || !item.date.isEmpty {
                    Text([item.company, item.date].filter { !$0.isEmpty }.joined(separator: " · "))
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundColor(Theme.muted)
                        .lineLimit(1)
                }
                if !item.approvalNo.isEmpty {
                    Tag(text: "موافقة \(item.approvalNo)", color: Theme.muted)
                }
                ForEach(Array(item.reasons.enumerated()), id: \.offset) { _, line in
                    HStack(alignment: .top, spacing: 6) {
                        Image(systemName: "circle.fill")
                            .font(.system(size: 4))
                            .foregroundColor(Theme.warn)
                            .padding(.top, 6)
                        Text(line)
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(Theme.ink)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Button {
                    Task { await done(item) }
                } label: {
                    HStack(spacing: 6) {
                        if busyNumber == item.number {
                            ProgressView()
                                .progressViewStyle(CircularProgressViewStyle(tint: Theme.ink))
                        } else {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.system(size: 13, weight: .bold))
                        }
                        Text("تمت المراجعة")
                    }
                }
                .buttonStyle(SoftButtonStyle())
                .disabled(busyNumber != nil)
            }
        }
    }

    private func load() async {
        guard let api = session.api else { return }
        if board == nil { loading = true }
        do {
            board = try await api.reviewBoard()
            error = nil
        } catch {
            self.error = session.message(for: error)
        }
        loading = false
    }

    private func done(_ item: ReviewItem) async {
        guard let api = session.api, busyNumber == nil else { return }
        busyNumber = item.number
        do {
            let left = try await api.reviewDone(item.number)
            if var board = board {
                board.items.removeAll { $0.number == item.number }
                board.count = left > 0 ? left : board.items.count
                self.board = board
            }
            Haptic.success()
        } catch {
            self.error = session.message(for: error)
            Haptic.error()
        }
        busyNumber = nil
    }
}
