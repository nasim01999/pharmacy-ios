import SwiftUI

struct MemosView: View {
    @EnvironmentObject var session: Session
    @EnvironmentObject var store: InvoicesStore
    @EnvironmentObject var router: Router
    @EnvironmentObject var today: TodayStore

    @State private var search = ""
    @State private var showSettings = false
    @State private var debounce: Task<Void, Never>?

    // تحديد مجموعة مذكرات وتحويلها وطبعها مرة واحدة
    @State private var selecting = false
    @State private var picked: Set<Int> = []
    @State private var batchSize = PrintPrefs.size
    @State private var showSizeMenu = false
    @State private var running = false
    @State private var batchError: String?
    @State private var outcome: BatchOutcome?
    @State private var showDays = false

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 10) {
                expiryBanner
                if let batchError = batchError {
                    Banner(kind: .bad, text: batchError)
                }
                searchBar
                if !store.accounts.isEmpty { chips }
                dayBar
                content
            }
            .padding(.horizontal, 14)
            .padding(.top, 8)
            .padding(.bottom, 26)
        }
        .background(Theme.bg.ignoresSafeArea())
        .scrollDismissesKeyboard(.interactively)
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
                HStack(spacing: 13) {
                    if !store.memos.isEmpty {
                        Button(selecting ? "إلغاء" : "تحديد") {
                            toggleSelecting()
                        }
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(Theme.accent)
                    }
                    Button {
                        Task { await refresh() }
                    } label: {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundColor(Theme.accent)
                    }
                }
            }
        }
        .safeAreaInset(edge: .bottom) {
            if selecting { selectBar }
        }
        .sheet(item: $outcome) { result in
            BatchResultView(outcome: result, onOpen: { number in
                outcome = nil
                selecting = false
                picked = []
                Task {
                    try? await Task.sleep(nanoseconds: 300_000_000)
                    router.path.append(.invoice(number))
                }
            }, onConfirmDuplicates: { ids in
                // بتبعت المكرر بس، بنفس مقاس الدفعة، ومعاها التأكيد
                guard let api = session.api else { return nil }
                return try? await api.batchConvert(ticketIDs: ids, print: true, size: batchSize,
                                                   confirmDuplicate: true)
            })
        }
        .refreshable {
            await refresh()
        }
        .task {
            if store.listState == .idle {
                await load()
            }
        }
        // رجع للتاب: بنحدّث المذكرات بس (العملاء والأيام ليهم كاش دقيقتين)،
        // عشان تحويل اتعمل على الكمبيوتر يبان من غير سحب
        .onAppear {
            guard store.listState != .idle, let api = session.api else { return }
            Task { await store.loadMemos(api: api, quiet: true) }
        }
        .onChange(of: search) { value in
            debounce?.cancel()
            debounce = Task {
                try? await Task.sleep(nanoseconds: 420_000_000)
                if Task.isCancelled { return }
                store.query = value
                if let api = session.api {
                    await store.loadMemos(api: api, quiet: true)
                }
            }
        }
        .sheet(isPresented: $showSettings) {
            SettingsView()
        }
        .sheet(isPresented: $showDays) {
            DaysSheet(days: daySummaries, selected: selectedKey) { pickedDay in
                Haptic.tap()
                store.flyDay = pickedDay == todayKey ? "" : pickedDay
                Task { await load(quiet: true) }
            }
        }
        .sheet(isPresented: $showSizeMenu) {
            MenuSheet(title: "مقاس الورق", items: paperItems) { picked in
                batchSize = picked
                PrintPrefs.size = picked
            }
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

    // MARK: - تحديد وتحويل مجموعة

    private var selectBar: some View {
        VStack(spacing: 0) {
            Divider().overlay(Theme.line)
            VStack(spacing: 8) {
                HStack(spacing: 10) {
                    Text("المحدد: \(picked.count)")
                        .font(.system(size: 12.5, weight: .bold))
                        .foregroundColor(Theme.ink)
                    if pickedCreated > 0 {
                        Text("· \(pickedCreated) اتعملوا قبل كده")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(Theme.warn)
                            .lineLimit(1)
                    }
                    Button(allPicked ? "إلغاء التحديد" : "تحديد الكل") {
                        if allPicked {
                            picked.removeAll()
                        } else {
                            picked = Set(memosForDay.map { $0.id })
                        }
                    }
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(Theme.accent)
                    Spacer(minLength: 4)
                    Button {
                        Haptic.tap()
                        showSizeMenu = true
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "doc.on.doc")
                                .font(.system(size: 10.5, weight: .bold))
                            Text(paperLabel(batchSize))
                                .font(.system(size: 12, weight: .bold))
                            Image(systemName: "chevron.down")
                                .font(.system(size: 8, weight: .bold))
                        }
                        .foregroundColor(Theme.ink)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 6)
                        .background(Theme.lightButton)
                        .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
                Button {
                    Task { await runBatch() }
                } label: {
                    HStack(spacing: 6) {
                        if running {
                            ProgressView()
                                .progressViewStyle(CircularProgressViewStyle(tint: .white))
                        } else {
                            Image(systemName: "printer.fill")
                                .font(.system(size: 14, weight: .bold))
                        }
                        Text(running ? "بحوّل وبطبع..." : "حوّل واطبع (\(picked.count))")
                    }
                }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(picked.isEmpty || running)
            }
            .padding(.horizontal, 14)
            .padding(.top, 8)
            .padding(.bottom, 6)
        }
        .background(Theme.bg)
    }

    private var allPicked: Bool {
        let list = memosForDay
        return !list.isEmpty && list.allSatisfy { picked.contains($0.id) }
    }

    private var paperItems: [MenuSheetItem] {
        ["A5_ON_A4", "A4", "A5"].map { size in
            MenuSheetItem(id: size, title: paperLabel(size), icon: "doc.on.doc", isOn: size == batchSize)
        }
    }

    private func paperLabel(_ size: String) -> String {
        switch size {
        case "A4": return "A4"
        case "A5": return "A5"
        case "A5_ON_A4": return "A5 على A4"
        default: return size
        }
    }

    private func toggleSelecting() {
        Haptic.tap()
        selecting.toggle()
        if !selecting { picked.removeAll() }
    }

    /// مذكرات مختارة اتعملت فاتورة قبل كده (هتتعمل تاني لو حوّلتها)
    private var pickedCreated: Int {
        store.memos.filter { picked.contains($0.id) && $0.invoiceNumber > 0 }.count
    }

    private func togglePick(_ id: Int) {
        if picked.contains(id) { picked.remove(id) } else { picked.insert(id) }
    }

    private func runBatch() async {
        guard let api = session.api, !running, !picked.isEmpty else { return }
        let ids = picked.sorted()
        guard ids.count <= 50 else {
            batchError = "أقصى عدد في المرة الواحدة 50 مذكرة. قلّل التحديد وجرّب تاني."
            return
        }
        running = true
        batchError = nil
        do {
            let result = try await api.batchConvert(ticketIDs: ids, print: true, size: batchSize)
            running = false
            outcome = result
            selecting = false
            picked = []
            Haptic.success()
            // بعد التحويل الأيام والعملاء اتغيّروا فعلاً، فبنكسر الكاش
            await store.loadFlyDays(api: api, force: true)
            await store.loadMemos(api: api, quiet: true)
            await store.loadAccounts(api: api, force: true)
            await today.load(api: api, quiet: true)
            await session.loadItems(force: true)
        } catch {
            running = false
            Haptic.error()
            // ممكن يكون بعض الفواتير اتعملت واتطبعت قبل ما الاتصال يقطع
            await store.loadMemos(api: api, quiet: true)
            await store.loadAccounts(api: api, force: true)
            await today.load(api: api, quiet: true)
            let text = session.message(for: error)
            batchError = "التحويل وقف في النص. اتأكد من التاجات قبل ما تعيد. \(text)"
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
                    .buttonStyle(SoftButtonStyle())
                }
            } else {
                VStack(spacing: 10) {
                    Banner(kind: .warn, text: message)
                    rows
                }
            }
        case .loaded:
            if memosForDay.isEmpty {
                emptyState
            } else {
                rows
            }
        }
    }

    // MARK: - الأيام

    private var todayKey: String { store.flyToday.isEmpty ? Format.todayKey() : store.flyToday }

    private var selectedKey: String { store.flySelectedDate }

    /// مذكرات اليوم المختار. السيرفر بيفلتر بالتاريخ، والفلترة دي شبكة أمان
    /// للنسخ القديمة اللي بتتجاهل date، وللمذكرات اللي وقتها مش مفهوم.
    private var memosForDay: [Memo] {
        store.memos.filter { memo in
            let key = memo.dayKey
            if key.isEmpty { return true }
            return key == selectedKey
        }
    }

    /// الأيام من /api/fly/days، ولو النسخة قديمة بنبنيها من المذكرات المحمّلة
    private var daySummaries: [DaySummary] {
        if !store.flyDays.isEmpty {
            var list = store.flyDays
            if !list.contains(where: { $0.date == todayKey }) {
                list.insert(DaySummary(date: todayKey), at: 0)
            }
            return list
        }
        var order: [String] = []
        var rows: [String: DaySummary] = [:]
        for memo in store.memos {
            let key = memo.dayKey
            guard !key.isEmpty else { continue }
            if rows[key] == nil {
                rows[key] = DaySummary(date: key)
                order.append(key)
            }
            rows[key]?.count += 1
            rows[key]?.total += memo.net
            if memo.printed {
                rows[key]?.printed += 1
            } else {
                rows[key]?.unprinted += 1
            }
        }
        if rows[todayKey] == nil {
            rows[todayKey] = DaySummary(date: todayKey)
            order.insert(todayKey, at: 0)
        }
        return order.compactMap { rows[$0] }.sorted { $0.date > $1.date }
    }

    /// زرار الأيام: بيفتح القايمة، ولو على يوم قديم بيظهر زرار رجوع للنهاردة
    private var dayBar: some View {
        HStack(spacing: 8) {
            Button {
                Haptic.tap()
                showDays = true
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "calendar")
                        .font(.system(size: 12, weight: .bold))
                    Text(Format.dayLabel(selectedKey))
                        .font(.system(size: 13, weight: .bold))
                        .lineLimit(1)
                    Image(systemName: "chevron.down")
                        .font(.system(size: 9, weight: .heavy))
                }
                .foregroundColor(Theme.accent)
                .padding(.horizontal, 11)
                .padding(.vertical, 8)
                .background(Theme.accent.opacity(0.10))
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            }
            .buttonStyle(.plain)

            Button {
                Haptic.tap()
                store.allSales.toggle()
                Task { await load(quiet: true) }
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: store.allSales ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: 12, weight: .bold))
                    Text("كل البيعات")
                        .font(.system(size: 12.5, weight: .bold))
                        .lineLimit(1)
                }
                .foregroundColor(store.allSales ? .white : Theme.ink)
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .background(store.allSales ? Theme.accent : Theme.lightButton)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            }
            .buttonStyle(.plain)

            Spacer(minLength: 0)
            if !store.flyDay.isEmpty {
                Button {
                    Haptic.tap()
                    store.flyDay = ""
                    Task { await load(quiet: true) }
                } label: {
                    Text("النهاردة")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(Theme.ink)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 7)
                        .background(Theme.lightButton)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
    }

    @ViewBuilder
    private var rows: some View {
        Text("\(Format.dayLabel(selectedKey)) · \(memosForDay.count) مذكرة")
            .font(.system(size: 11))
            .foregroundColor(Theme.muted)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 2)
        ForEach(memosForDay) { memo in
            if selecting {
                Button {
                    Haptic.tap()
                    togglePick(memo.id)
                } label: {
                    HStack(alignment: .top, spacing: 9) {
                        CheckBox(on: picked.contains(memo.id))
                            .padding(.top, 13)
                        MemoCard(memo: memo)
                    }
                }
                .buttonStyle(.plain)
            } else {
                NavigationLink(value: Route.ticket(memo.id)) {
                    MemoCard(memo: memo)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var emptyState: some View {
        EmptyCard(icon: "doc.text", title: emptyTitle)
    }

    private var emptyTitle: String {
        if !store.query.isEmpty { return "مفيش فاتورة مذكرتها فيها «\(store.query)»" }
        let day = store.flyDay.isEmpty ? "" : Format.dayLabel(selectedKey)
        if day.isEmpty {
            return store.allSales ? "مفيش بيعات النهاردة" : "مفيش فواتير النهاردة"
        }
        return store.allSales ? "مفيش بيعات في \(day)" : "مفيش مذكرات في \(day)"
    }

    // MARK: - التحميل

    /// الطلبات التلاتة مع بعض بدل ورا بعض: القايمة بتظهر أول ما المذكرات توصل،
    /// والعملاء والأيام ليهم كاش دقيقتين فالرجوع للتاب بيبعت طلب واحد بس.
    private func load(quiet: Bool = false) async {
        guard let api = session.api else { return }
        async let days: Void = store.loadFlyDays(api: api)
        async let memos: Void = store.loadMemos(api: api, quiet: quiet)
        async let accounts: Void = store.loadAccounts(api: api)
        _ = await (days, memos, accounts)
    }

    /// سحب للتحديث: بيجبر العملاء والأيام كمان
    private func refresh() async {
        guard let api = session.api else { return }
        async let days: Void = store.loadFlyDays(api: api, force: true)
        async let memos: Void = store.loadMemos(api: api, quiet: true)
        async let accounts: Void = store.loadAccounts(api: api, force: true)
        _ = await (days, memos, accounts)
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
                    if memo.printed {
                        Tag(text: "تم الطباعة", color: Theme.good, icon: "checkmark")
                    }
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
                if memo.invoiceNumber > 0 && !memo.printed {
                    Text("اتعملت #\(memo.invoiceNumber) · لسه ماتطبعتش")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundColor(Theme.warn)
                }
            }
        }
    }
}
