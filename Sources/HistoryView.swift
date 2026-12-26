import SwiftUI

struct HistoryView: View {
    @EnvironmentObject var session: Session
    @EnvironmentObject var store: InvoicesStore

    @State private var share: ShareItem?
    @State private var note: String?
    @State private var noteKind: Banner.Kind = .info
    @State private var busyNumber: Int?
    @State private var menuItem: HistoryItem?

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 10) {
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
        .sheet(item: $share) { item in
            ShareSheet(items: [item.url])
        }
        .sheet(item: $menuItem) { item in
            MenuSheet(title: "فاتورة #\(item.number)", items: [
                MenuSheetItem(id: "print", title: "اطبع على طابعة الصيدلية", icon: "printer"),
                MenuSheetItem(id: "pdf", title: "عرض الـ PDF", icon: "doc.richtext")
            ]) { picked in
                Task {
                    if picked == "print" {
                        await printItem(item)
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
                .buttonStyle(SoftButtonStyle(height: 44))
            }
        case .loaded:
            if store.history.isEmpty {
                EmptyCard(icon: "clock", title: "مفيش فواتير في السجل",
                          hint: "كل فاتورة بتتعمل من البرنامج أو من الموبايل بتتحفظ هنا.")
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
                        Text("\(Format.money(item.total)) ج")
                            .font(.system(size: 14.5, weight: .heavy))
                            .foregroundColor(Theme.accent)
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

    private func printItem(_ item: HistoryItem) async {
        guard let api = session.api else { return }
        busyNumber = item.number
        do {
            let message = try await api.printInvoice(item.number, size: PrintPrefs.size)
            noteKind = .ok
            note = "فاتورة \(item.number): \(message)"
            Haptic.success()
            await load(quiet: true)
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
            share = ShareItem(url: url)
        } catch {
            noteKind = .bad
            note = session.message(for: error)
        }
        busyNumber = nil
    }
}
