import SwiftUI

struct MemosView: View {
    @EnvironmentObject var session: Session
    @EnvironmentObject var store: InvoicesStore
    @EnvironmentObject var router: Router

    @State private var search = ""
    @State private var showSettings = false
    @State private var debounce: Task<Void, Never>?

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 10) {
                expiryBanner
                searchBar
                if !store.accounts.isEmpty { chips }
                content
            }
            .padding(.horizontal, 14)
            .padding(.top, 8)
            .padding(.bottom, 26)
        }
        .background(Theme.bg.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                Button {
                    showSettings = true
                } label: {
                    Image(systemName: "gearshape")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(Theme.accent)
                }
            }
            ToolbarItem(placement: .principal) {
                VStack(spacing: 1) {
                    Text("فواتير Fly")
                        .font(.system(size: 16, weight: .heavy))
                        .foregroundColor(Theme.ink)
                    if !session.pharmacy.isEmpty {
                        Text(session.pharmacy)
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundColor(Theme.muted)
                            .lineLimit(1)
                    }
                }
            }
            ToolbarItem(placement: .navigationBarTrailing) {
                Button {
                    Task { await refresh() }
                } label: {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(Theme.accent)
                }
            }
        }
        .refreshable {
            await refresh()
        }
        .task {
            if store.listState == .idle {
                await load()
            }
        }
        .onChange(of: search) { value in
            debounce?.cancel()
            debounce = Task {
                try? await Task.sleep(nanoseconds: 420_000_000)
                if Task.isCancelled { return }
                store.query = value
                await load(quiet: true)
            }
        }
        .sheet(isPresented: $showSettings) {
            SettingsView()
        }
    }

    /// تحذير أحمر لما الصلاحية تفضل يومين أو أقل
    @ViewBuilder
    private var expiryBanner: some View {
        if let info = Signing.current, info.isCritical {
            Button {
                showSettings = true
            } label: {
                HStack(spacing: 9) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.system(size: 13, weight: .bold))
                    VStack(alignment: .leading, spacing: 2) {
                        Text("صلاحية التطبيق: \(info.remainingText)")
                            .font(.system(size: 13, weight: .heavy))
                        Text("ثبّته تاني من Sideloadly")
                            .font(.system(size: 11.5, weight: .semibold))
                    }
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.forward")
                        .font(.system(size: 11, weight: .bold))
                }
                .foregroundColor(Theme.bad)
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .background(Theme.badBG)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: - البحث والفلاتر

    private var searchBar: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(Theme.muted)
            TextField("دوّر في نص الملاحظة", text: $search)
                .font(.system(size: 14.5))
                .autocorrectionDisabled(true)
                .textInputAutocapitalization(.never)
                .submitLabel(.search)
                .onSubmit {
                    store.query = search
                    Task { await load(quiet: true) }
                }
            if !search.isEmpty {
                Button {
                    search = ""
                    store.query = ""
                    Task { await load(quiet: true) }
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 15))
                        .foregroundColor(Theme.muted.opacity(0.7))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(Theme.card)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(Theme.line, lineWidth: 1)
        )
    }

    private var chips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 7) {
                chip(title: "الكل", count: nil, selected: store.company.isEmpty) {
                    store.company = ""
                    Task { await load(quiet: true) }
                }
                ForEach(store.accounts) { account in
                    chip(title: account.name, count: account.count, selected: store.company == account.name) {
                        store.company = store.company == account.name ? "" : account.name
                        Task { await load(quiet: true) }
                    }
                }
            }
            .padding(.vertical, 1)
        }
    }

    private func chip(title: String, count: Int?, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Text(title)
                    .font(.system(size: 12.5, weight: .bold))
                    .lineLimit(1)
                if let count = count {
                    Text("\(count)")
                        .font(.system(size: 10.5, weight: .heavy))
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1)
                        .background((selected ? Color.white : Theme.muted).opacity(0.22))
                        .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
                }
            }
            .foregroundColor(selected ? .white : Theme.ink)
            .padding(.horizontal, 11)
            .padding(.vertical, 7)
            .background(selected ? Theme.accent : Theme.card)
            .clipShape(Capsule())
            .overlay(
                Capsule().stroke(selected ? Color.clear : Theme.line, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    // MARK: - المحتوى

    @ViewBuilder
    private var content: some View {
        switch store.listState {
        case .idle, .loading:
            if store.memos.isEmpty {
                ForEach(0..<3, id: \.self) { _ in
                    SkeletonCard()
                }
            } else {
                rows
            }
        case .failed(let message):
            if store.memos.isEmpty {
                VStack(spacing: 10) {
                    Banner(kind: .bad, text: message)
                    Button {
                        Task { await load() }
                    } label: {
                        Text("جرّب تاني")
                    }
                    .buttonStyle(SoftButtonStyle(height: 44))
                }
            } else {
                VStack(spacing: 10) {
                    Banner(kind: .warn, text: message)
                    rows
                }
            }
        case .loaded:
            if store.memos.isEmpty {
                emptyState
            } else {
                rows
            }
        }
    }

    private var rows: some View {
        ForEach(store.memos) { memo in
            NavigationLink(value: Route.ticket(memo.id)) {
                MemoCard(memo: memo)
            }
            .buttonStyle(.plain)
        }
    }

    private var emptyState: some View {
        EmptyCard(icon: "doc.text",
                  title: store.query.isEmpty ? "مفيش فواتير عليها ملاحظات"
                                             : "مفيش فاتورة مذكرتها فيها «\(store.query)»",
                  hint: store.query.isEmpty
                        ? "الفواتير اللي بتتحفظ بملاحظة من Fly (زرار M أو Ctrl+M) هي اللي بتظهر هنا."
                        : "جرّب كلمة تانية من نص الملاحظة.")
    }

    // MARK: - التحميل

    private func load(quiet: Bool = false) async {
        guard let api = session.api else { return }
        await store.loadMemos(api: api, quiet: quiet)
        if store.accounts.isEmpty {
            await store.loadAccounts(api: api)
        }
    }

    private func refresh() async {
        guard let api = session.api else { return }
        await store.loadMemos(api: api, quiet: true)
        await store.loadAccounts(api: api)
    }
}

struct MemoCard: View {
    let memo: Memo

    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    NumberBadge(text: "#\(memo.id)")
                    Text(Format.shortTime(memo.time))
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundColor(Theme.muted)
                    Spacer(minLength: 4)
                    Text("\(Format.money(memo.net)) ج")
                        .font(.system(size: 15, weight: .heavy))
                        .foregroundColor(Theme.accent)
                }
                if !memo.customer.isEmpty {
                    HStack(spacing: 6) {
                        Text(memo.customer)
                            .font(.system(size: 14.5, weight: .bold))
                            .foregroundColor(Theme.ink)
                            .lineLimit(1)
                        if memo.isReturn { Tag(text: "مرتجع") }
                    }
                }
                if !memo.memo.isEmpty {
                    Text(memo.memo)
                        .font(.system(size: 12.5))
                        .foregroundColor(Theme.muted)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                }
            }
        }
    }
}
