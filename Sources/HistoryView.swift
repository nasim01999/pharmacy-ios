import SwiftUI

struct HistoryView: View {
    @EnvironmentObject var session: Session
    @EnvironmentObject var store: InvoicesStore

    @State private var preview: PreviewFile?
    @State private var note: String?
    @State private var noteKind: Banner.Kind = .info
    @State private var busyNumber: Int?
    @State private var menuItem: HistoryItem?
    @State private var gate: ReviewGate?
    @State private var gateItem: HistoryItem?

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 10) {
                if !session.allow.anyAllowed {
                    Banner(kind: .warn, text: "مفيش أقسام مفعّلة على الجهاز ده غير السجل. كلّم اللي بيدير البرنامج.")
                }
                if let note = note {
                    Banner(kind: noteKind, text: note)
                }
                content
            }
            .padding(.horizontal, 14)
            .padding(.top, 8)
            .padding(.bottom, 26)
        }
        .background(Theme.bg.ignoresSafeArea())
        .navigationTitle("السجل")
        .navigationBarTitleDisplayMode(.inline)
        .refreshable {
            await load(quiet: true)
        }
        .task {
            if store.historyState == .idle { await load() }
        }
        .onAppear {
            // لما يرجع للتاب: التاجات (اتطبع / لسه) بتتحدّث
            if store.historyState == .loaded {
                Task { await load(quiet: true) }
            }
        }
        .sheet(item: $preview) { file in
            PDFPreview(file: file)
        }
        .sheet(item: $gate) { gate in
            ReviewGateView(gate: gate) {
                guard let item = gateItem else { return }
                Task { await printItem(item, confirm: true) }
            }
        }
        .sheet(item: $menuItem) { item in
            MenuSheet(title: "فاتورة #\(item.number)", items: menuItems(for: item)) { picked in
                Task {
                    if picked == "print" {
                        await printItem(item)
                    } else if picked == "approval" {
                        await openApproval(item)
                    } else {
                        await openPDF(item)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var content: some View {
        switch store.historyState {
        case .idle, .loading:
            if store.history.isEmpty {
                ForEach(0..<3, id: \.self) { _ in SkeletonCard(lines: 2) }
            } else {
                rows
            }
        case .failed(let message):
            VStack(spacing: 10) {
                Banner(kind: .bad, text: message)
                Button {
                    Task { await load() }
                } label: {
                    Text("جرّب تاني")
                }
                .buttonStyle(SoftButtonStyle())
            }
        case .loaded:
            if store.history.isEmpty {
                EmptyCard(icon: "clock", title: "مفيش فواتير في السجل")
            } else {
                rows
            }
        }
    }

    @ViewBuilder
    private var rows: some View {
        Text("آخر \(store.history.count) فاتورة")
            .font(.system(size: 11))
            .foregroundColor(Theme.muted)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 2)
        ForEach(store.history) { item in
            Card(padding: 12) {
                HStack(spacing: 10) {
                    VStack(alignment: .leading, spacing: 5) {
                        HStack(spacing: 8) {
                            NumberBadge(text: "#\(item.number)")
                            Text(item.date)
                                .font(.system(size: 11.5, weight: .semibold))
                                .foregroundColor(Theme.muted)
                        }
                        if !item.patient.isEmpty {
                            Text(item.patient)
                                .font(.system(size: 14, weight: .bold))
                                .foregroundColor(Theme.ink)
                                .lineLimit(1)
                        }
                        Text(Format.shortTime(item.time))
                            .font(.system(size: 11))
                            .foregroundColor(Theme.muted)
                    }
                    Spacer(minLength: 0)
                    VStack(alignment: .trailing, spacing: 6) {
                        if item.printed {
                            Tag(text: "تم الطباعة", color: Theme.good, icon: "checkmark")
                        }
                        if let approval = item.approval, approval.daysLeft <= 2 {
                            Tag(text: "الموافقة " + approvalHint(approval.daysLeft),
                                color: Theme.warn, icon: "clock")
                        }
                        if item.hasTotal {
                            Text("\(Format.money(item.total)) ج")
                                .font(.system(size: 14.5, weight: .heavy))
                                .foregroundColor(Theme.accent)
                        }
                        if busyNumber == item.number {
                            ProgressView()
                        } else {
                            Button {
                                Haptic.tap()
                                menuItem = item
                            } label: {
                                Image(systemName: "ellipsis.circle")
                                    .font(.system(size: 18, weight: .semibold))
                                    .foregroundColor(Theme.accent)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
        }
    }

    private func load(quiet: Bool = false) async {
        guard let api = session.api else { return }
        await store.loadHistory(api: api, quiet: quiet)
    }

    /// خيارات الفاتورة: طباعة، موافقتها، ومعاينة الفاتورة المحوّلة.
    /// الموافقة بتظهر بس لما تكون موجودة على الكمبيوتر، عشان مفيش 404 من غير داعي.
    private func menuItems(for item: HistoryItem) -> [MenuSheetItem] {
        var items: [MenuSheetItem] = [
            MenuSheetItem(id: "print", title: "اطبع على طابعة الصيدلية", icon: "printer")
        ]
        if let approval = item.approval {
            let title = approval.daysLeft <= 2
                ? "عرض الموافقة (\(approvalHint(approval.daysLeft)))"
                : "عرض الموافقة"
            items.append(MenuSheetItem(id: "approval", title: title, icon: "checkmark.seal"))
        }
        items.append(MenuSheetItem(id: "pdf", title: "معاينة الفاتورة المحوّلة", icon: "doc.richtext"))
        return items
    }

    private func approvalHint(_ days: Int) -> String {
        if days <= 0 { return "آخر يوم" }
        return "فاضل " + Format.days(days)
    }

    private func openApproval(_ item: HistoryItem) async {
        guard let api = session.api, let approval = item.approval else { return }
        busyNumber = item.number
        do {
            let data = try await api.approvalPDF(approval.url)
            let url = FileManager.default.temporaryDirectory
                .appendingPathComponent("approval-\(item.number).pdf")
            try data.write(to: url, options: .atomic)
            preview = PreviewFile(url: url, title: "موافقة الفاتورة #\(item.number)")
        } catch {
            noteKind = .bad
            note = session.message(for: error)
            Haptic.error()
            // الملف اتشال من على الكمبيوتر: نحدّث السجل عشان الخيار يختفي
            if (error as? ApiError)?.status == 404 { await load(quiet: true) }
        }
        busyNumber = nil
    }

    private func printItem(_ item: HistoryItem, confirm: Bool? = false) async {
        guard let api = session.api else { return }
        busyNumber = item.number
        do {
            let message = try await api.printInvoice(item.number, size: PrintPrefs.size, confirm: confirm)
            noteKind = .ok
            note = "فاتورة \(item.number): \(message)"
            Haptic.success()
            await load(quiet: true)
        } catch let err as ApiError where err.code == "review_confirm" {
            // بوابة المراجعة: بنعرض الأسباب وهو يقرر
            gateItem = item
            gate = ReviewGate(json: err.payload)
        } catch {
            noteKind = .bad
            note = session.message(for: error)
            Haptic.error()
        }
        busyNumber = nil
    }

    private func openPDF(_ item: HistoryItem) async {
        guard let api = session.api else { return }
        busyNumber = item.number
        do {
            let data = try await api.pdf(item.number)
            let url = FileManager.default.temporaryDirectory
                .appendingPathComponent("invoice-\(item.number).pdf")
            try data.write(to: url, options: .atomic)
            preview = PreviewFile(url: url, title: "فاتورة #\(item.number)")
        } catch {
            noteKind = .bad
            note = session.message(for: error)
        }
        busyNumber = nil
    }
}
