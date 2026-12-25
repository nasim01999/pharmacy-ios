import SwiftUI

struct TicketView: View {
    let ticketID: Int

    @EnvironmentObject var session: Session
    @EnvironmentObject var store: InvoicesStore
    @EnvironmentObject var router: Router

    @State private var detail: TicketDetail?
    @State private var error: String?
    @State private var loading = true

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                if let error = error {
                    Banner(kind: .bad, text: error)
                    Button {
                        Task { await load(force: true) }
                    } label: {
                        Text("جرّب تاني")
                    }
                    .buttonStyle(SoftButtonStyle(height: 44))
                }
                if loading && detail == nil {
                    SkeletonCard()
                    SkeletonCard(lines: 4)
                } else if let detail = detail {
                    headerCard(detail)
                    linesCard(detail)
                    notesCard(detail)
                }
            }
            .padding(.horizontal, 14)
            .padding(.top, 10)
            .padding(.bottom, 20)
        }
        .background(Theme.bg.ignoresSafeArea())
        .navigationTitle("الفاتورة")
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom) {
            if let detail = detail, !detail.rows.isEmpty {
                bottomBar
            }
        }
        .task {
            await load()
        }
        .refreshable {
            await load(force: true)
        }
    }

    // MARK: - الأجزاء

    private func headerCard(_ detail: TicketDetail) -> some View {
        Card {
            VStack(alignment: .leading, spacing: 7) {
                HStack(spacing: 8) {
                    NumberBadge(text: "Fly #\(detail.head.id)")
                    if detail.head.isReturn { Tag(text: "مرتجع") }
                    if detail.isTwin { Tag(text: "أصل + صورة", color: Theme.accent) }
                    Spacer(minLength: 0)
                }
                Text(Format.shortTime(detail.head.time))
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(Theme.muted)
                if !detail.head.customer.isEmpty {
                    Text(detail.head.customer)
                        .font(.system(size: 15.5, weight: .bold))
                        .foregroundColor(Theme.ink)
                }
                if !detail.memo.isEmpty {
                    HStack(alignment: .top, spacing: 6) {
                        Image(systemName: "text.bubble.fill")
                            .font(.system(size: 11))
                            .foregroundColor(Theme.warn)
                            .padding(.top, 3)
                        Text(detail.memo)
                            .font(.system(size: 13))
                            .foregroundColor(Theme.ink.opacity(0.85))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(9)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Theme.warnBG)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
            }
        }
    }

    private func linesCard(_ detail: TicketDetail) -> some View {
        Card(padding: 12) {
            VStack(spacing: 0) {
                tableHeader
                Divider().overlay(Theme.line)
                if detail.lines.isEmpty {
                    Text("الفاتورة دي مفيهاش أصناف")
                        .font(.system(size: 13))
                        .foregroundColor(Theme.muted)
                        .padding(.vertical, 18)
                } else {
                    ForEach(detail.lines) { line in
                        lineRow(line)
                        Divider().overlay(Theme.line.opacity(0.7))
                    }
                }
                HStack {
                    Text("إجمالي الأصناف")
                        .font(.system(size: 13.5, weight: .bold))
                        .foregroundColor(Theme.ink)
                    Spacer(minLength: 0)
                    Text("\(Format.money(detail.total)) ج")
                        .font(.system(size: 17, weight: .heavy))
                        .foregroundColor(Theme.accent)
                }
                .padding(.top, 10)
            }
        }
    }

    private var tableHeader: some View {
        HStack(spacing: 4) {
            Text("الصنف")
                .frame(maxWidth: .infinity, alignment: .leading)
            Text("علب").frame(width: 34)
            Text("وحدات").frame(width: 42)
            Text("السعر").frame(width: 54)
            Text("القيمة").frame(width: 58)
        }
        .font(.system(size: 10.5, weight: .bold))
        .foregroundColor(Theme.muted)
        .padding(.vertical, 7)
    }

    private func lineRow(_ line: TicketLine) -> some View {
        HStack(spacing: 4) {
            Text(line.name)
                .font(.system(size: 12.5, weight: .semibold))
                .foregroundColor(Theme.ink)
                .lineLimit(2)
                .frame(maxWidth: .infinity, alignment: .leading)
            Text(line.packs > 0 ? "\(line.packs)" : "—")
                .frame(width: 34)
            Text(line.units > 0 ? "\(line.units)" : "—")
                .frame(width: 42)
            Text(Format.money(line.price))
                .frame(width: 54)
            Text(Format.money(line.value))
                .frame(width: 58)
        }
        .font(.system(size: 11.5))
        .foregroundColor(Theme.ink.opacity(0.9))
        .padding(.vertical, 7)
    }

    @ViewBuilder
    private func notesCard(_ detail: TicketDetail) -> some View {
        let notes = warnings(detail)
        if !notes.isEmpty {
            Card {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(notes, id: \.self) { note in
                        HStack(alignment: .top, spacing: 6) {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .font(.system(size: 10.5))
                                .foregroundColor(Theme.warn)
                                .padding(.top, 2)
                            Text(note)
                                .font(.system(size: 12.5, weight: .semibold))
                                .foregroundColor(Theme.warn)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
            }
        }
    }

    private func warnings(_ detail: TicketDetail) -> [String] {
        var notes: [String] = []
        if detail.rows.isEmpty { notes.append("الفاتورة دي مفيهاش أصناف تتحمّل على صفحة General") }
        if detail.skipped > 0 { notes.append("\(detail.skipped) سطر ماتحمّلش (كمية صفر أو سالبة، أو من غير سعر)") }
        if detail.returned { notes.append("فاتورة مرتجع: هتتعمل «مرتجع»") }
        if detail.isTwin { notes.append("حساب مستشفى/تأمين: هتتطبع أصل + صورة واسم الحساب تحت «فاتورة»") }
        return notes
    }

    private var bottomBar: some View {
        VStack(spacing: 0) {
            Divider().overlay(Theme.line)
            Button {
                Haptic.tap()
                router.path.append(.edit(ticketID))
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "square.and.pencil")
                        .font(.system(size: 15, weight: .bold))
                    Text("استخدم في General")
                }
            }
            .buttonStyle(PrimaryButtonStyle())
            .padding(.horizontal, 14)
            .padding(.top, 10)
            .padding(.bottom, 6)
        }
        .background(Theme.bg)
    }

    // MARK: - التحميل

    private func load(force: Bool = false) async {
        guard let api = session.api else { return }
        loading = true
        do {
            let fresh = try await store.ticket(api: api, id: ticketID, force: force)
            detail = fresh
            error = nil
        } catch {
            let message = session.message(for: error)
            self.error = message
        }
        loading = false
    }
}
