import SwiftUI

struct TodayView: View {
    @EnvironmentObject var session: Session
    @EnvironmentObject var today: TodayStore

    /// التحديث التلقائي بيشتغل بس طول ما التاب ده هو المفتوح
    var isActive: Bool = true

    @State private var showSettings = false
    @State private var showDays = false
    @State private var showSizeMenu = false
    @State private var showReview = false
    @State private var showFailures = false

    private let paperSizes = ["A5_ON_A4", "A4", "A5"]

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 11) {
                if let message = today.printError {
                    Banner(kind: .bad, text: message)
                }
                content
            }
            .padding(.horizontal, 14)
            .padding(.top, 8)
            .padding(.bottom, 20)
        }
        .background(Theme.bg.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                HStack(spacing: 9) {
                    Button {
                        showSettings = true
                    } label: {
                        Image(systemName: "gearshape")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundColor(Theme.accent)
                    }
                    if let info = Signing.current {
                        Button {
                            showSettings = true
                        } label: {
                            HStack(spacing: 4) {
                                Circle()
                                    .fill(info.isCritical ? Theme.bad : Theme.good)
                                    .frame(width: 6, height: 6)
                                Text(info.shortText)
                                    .font(.system(size: 11, weight: .heavy))
                                    .foregroundColor(info.isCritical ? Theme.bad : Theme.good)
                                    .lineLimit(1)
                            }
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background((info.isCritical ? Theme.bad : Theme.good).opacity(0.12))
                            .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            ToolbarItem(placement: .principal) {
                VStack(spacing: 1) {
                    Text("اليوم")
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
                HStack(spacing: 10) {
                    Button {
                        showReview = true
                    } label: {
                        Image(systemName: "checklist")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundColor(Theme.accent)
                    }
                    .buttonStyle(.plain)
                    Button {
                        Task { await refreshNow() }
                    } label: {
                        ZStack {
                            Circle()
                                .fill(onlineColor.opacity(0.18))
                                .frame(width: 22, height: 22)
                            Circle()
                                .fill(onlineColor)
                                .frame(width: 9, height: 9)
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .safeAreaInset(edge: .bottom) {
            if let data = today.data, !data.invoices.isEmpty {
                printBar
            }
        }
        .refreshable {
            await load(quiet: true)
        }
        .task(id: isActive) {
            today.session = session
            if today.state == .idle {
                await load()
            }
            guard isActive else { return }
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 10_000_000_000)
                if Task.isCancelled { return }
                await tick()
            }
        }
        .sheet(isPresented: $showSettings) {
            SettingsView()
        }
        .sheet(item: $today.review) { gate in
            ReviewGateView(gate: gate) {
                Task {
                    guard let api = session.api else { return }
                    await today.printSelected(api: api, confirm: true)
                }
            }
        }
        .sheet(isPresented: $showReview) {
            ReviewScreen()
        }
        .sheet(isPresented: $showFailures) {
            FailuresScreen()
        }
        .sheet(isPresented: $showSizeMenu) {
            MenuSheet(title: "مقاس الورق", items: paperItems) { picked in
                today.setSize(picked)
            }
        }
        .sheet(item: $today.result, onDismiss: { today.selected = [] }) { result in
            PrintResultView(result: result, requestedSize: today.size)
        }
        .sheet(isPresented: $showDays) {
            DaysSheet(days: today.days, selected: today.isToday ? (today.data?.date ?? "") : today.day) { picked in
                Task {
                    guard let api = session.api else { return }
                    await today.open(day: picked, api: api)
                }
            }
        }
        .navigationDestination(for: Int.self) { number in
            TodayInvoiceView(number: number)
        }
    }

    // MARK: - المحتوى

    @ViewBuilder
    private var content: some View {
        dayBar
        if let stale = today.stale {
            Banner(kind: .warn,
                   text: (today.lastGoodText.isEmpty ? "" : "آخر تحديث \(today.lastGoodText) · ") + stale)
        }
        if let health = today.watch, health.noPDFToday {
            Banner(kind: .warn, text: health.message.isEmpty ? "حارس المراجعة: مفيش PDF النهاردة." : health.message)
        }
        if let retryError = today.retryError {
            Banner(kind: .bad, text: retryError)
        }
        if let retryNote = today.retryNote, !retryNote.isEmpty {
            Banner(kind: .ok, text: retryNote)
        }
        if let archiveError = today.archiveError {
            Banner(kind: .bad, text: archiveError)
        }
        if let data = today.data {
            summaryCard(data)
            if today.isToday && data.hasWatch && !data.watch.on { watchCard(data) }
            if today.isToday && !today.visibleProblems.isEmpty { problemsCard(today.visibleProblems) }
            if today.isToday && today.dismissedCount > 0 { archiveRow }
            if today.isToday && !today.visibleUnknown.isEmpty { unknownCard(today.visibleUnknown) }
            if today.isToday && data.reviewCount > 0 { reviewCard(data) }
            if data.invoices.isEmpty {
                EmptyCard(icon: "sun.haze",
                          title: today.isToday ? "مفيش فواتير اتحوّلت النهاردة" : "مفيش فواتير في اليوم ده")
            } else {
                if data.companies.count > 1 { chips(data.companies) }
                selectRow
                invoiceRows
            }
        } else if case .failed(let message) = today.state {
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
            SkeletonCard(lines: 2)
            SkeletonCard(lines: 4)
            SkeletonCard(lines: 3)
        }
    }

    /// شريط اليوم: بيفتح قايمة الأيام، ولو على يوم قديم بيظهر زرار رجوع للنهاردة
    private var dayBar: some View {
        HStack(spacing: 8) {
            Button {
                Task {
                    if let api = session.api { await today.loadDays(api: api) }
                    showDays = true
                }
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "calendar")
                        .font(.system(size: 12, weight: .bold))
                    Text(today.dayLabel)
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
            Spacer(minLength: 0)
            if !today.isToday {
                Button {
                    Task {
                        guard let api = session.api else { return }
                        await today.open(day: "", api: api)
                    }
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

    private func summaryCard(_ data: TodayData) -> some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 7) {
                    Image(systemName: "sun.max.fill")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(Theme.warn)
                    Text(dayText(data.date))
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(Theme.ink)
                    Spacer(minLength: 4)
                    if data.hasWatch && data.watch.on && !data.watch.mode.isEmpty {
                        Text(data.watch.isSilent ? "صامت" : "عادي")
                            .font(.system(size: 10, weight: .heavy))
                            .foregroundColor(data.watch.isSilent ? Theme.good : Theme.muted)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background((data.watch.isSilent ? Theme.good : Theme.muted).opacity(0.12))
                            .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
                    }
                    if data.autoCount > 0 || data.manualCount > 0 {
                        Text("تلقائي \(data.autoCount) · يدوي \(data.manualCount)")
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundColor(Theme.muted)
                    }
                }
                metric(value: "\(data.count)", title: "فاتورة اتحوّلت")
                if data.heldCount > 0 {
                    HStack(spacing: 6) {
                        Image(systemName: "lock.fill")
                            .font(.system(size: 11, weight: .bold))
                        Text("\(data.heldCount) فاتورة محتجزة محتاجة تعديل قبل الطباعة")
                            .font(.system(size: 12, weight: .bold))
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                    }
                    .foregroundColor(Theme.bad)
                }
                if !data.printer.isEmpty {
                    HStack(spacing: 5) {
                        Image(systemName: "printer")
                            .font(.system(size: 10.5, weight: .semibold))
                        Text(data.printer)
                            .font(.system(size: 11, weight: .semibold))
                            .lineLimit(1)
                    }
                    .foregroundColor(Theme.muted)
                }
            }
        }
    }

    private func metric(value: String, title: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value)
                .font(.system(size: 22, weight: .heavy))
                .foregroundColor(Theme.accent)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(title)
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(Theme.muted)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func watchCard(_ data: TodayData) -> some View {
        Card {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    Image(systemName: "exclamationmark.octagon.fill")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(Theme.bad)
                    Text("مراقبة المجلد متوقفة")
                        .font(.system(size: 14, weight: .heavy))
                        .foregroundColor(Theme.bad)
                    Spacer(minLength: 0)
                }
                if !data.watch.folder.isEmpty {
                    Text(data.watch.folder)
                        .font(.system(size: 11))
                        .foregroundColor(Theme.muted)
                        .lineLimit(2)
                        .environment(\.layoutDirection, .leftToRight)
                }
                if !data.watch.lastScan.isEmpty {
                    Text("آخر فحص: \(data.watch.lastScan)")
                        .font(.system(size: 11))
                        .foregroundColor(Theme.muted)
                }
            }
        }
        .overlay(
            RoundedRectangle(cornerRadius: Theme.radius, style: .continuous)
                .stroke(Theme.bad.opacity(0.35), lineWidth: 1.5)
        )
    }

    private func problemsCard(_ problems: [TodayProblem]) -> some View {
        Card {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 6) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(Theme.warn)
                    Text("ملفات ماتحوّلتش (\(problems.count))")
                        .font(.system(size: 13.5, weight: .heavy))
                        .foregroundColor(Theme.warn)
                    Spacer(minLength: 0)
                }
                ForEach(problems) { problem in
                    VStack(alignment: .leading, spacing: 3) {
                        Text(problem.file)
                            .font(.system(size: 12.5, weight: .bold))
                            .foregroundColor(Theme.ink)
                            .lineLimit(2)
                        if !problem.company.isEmpty {
                            Text(problem.company)
                                .font(.system(size: 11))
                                .foregroundColor(Theme.muted)
                        }
                        if !problem.reason.isEmpty {
                            Text(problem.reason)
                                .font(.system(size: 11.5, weight: .semibold))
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
                                Task {
                                    guard let api = session.api else { return }
                                    await today.retry(problem, api: api)
                                }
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
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(9)
                    .padding(.trailing, 20)
                    .background(Theme.warnBG)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .overlay(alignment: .topTrailing) {
                        Button {
                            Haptic.tap()
                            Task { await today.archive(problem, api: session.api) }
                        } label: {
                            Image(systemName: "xmark")
                                .font(.system(size: 9, weight: .heavy))
                                .foregroundColor(Theme.muted)
                                .frame(width: 18, height: 18)
                                .background(Theme.card)
                                .clipShape(Circle())
                        }
                        .buttonStyle(.plain)
                        .padding(4)
                    }
                }
            }
        }
    }

    /// مدخل أرشيف «فشل القراءة» من شاشة اليوم
    private var archiveRow: some View {
        Button {
            Haptic.tap()
            showFailures = true
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "archivebox")
                    .font(.system(size: 12.5, weight: .bold))
                    .foregroundColor(Theme.muted)
                Text("فشل القراءة المحفوظة (\(today.dismissedCount))")
                    .font(.system(size: 12.5, weight: .bold))
                    .foregroundColor(Theme.ink)
                Spacer(minLength: 0)
                Image(systemName: "chevron.forward")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundColor(Theme.muted)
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
        .buttonStyle(.plain)
    }

    private func unknownCard(_ files: [TodayUnknown]) -> some View {
        Card {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 6) {
                    Image(systemName: "questionmark.folder.fill")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(Theme.muted)
                    Text("ملفات مش معروفة (\(files.count))")
                        .font(.system(size: 13.5, weight: .heavy))
                        .foregroundColor(Theme.ink)
                    Spacer(minLength: 0)
                }
                Text("البرنامج شاف الملفات دي في المجلد بس مش عارف يتحوّلها.")
                    .font(.system(size: 11.5))
                    .foregroundColor(Theme.muted)
                ForEach(files) { file in
                    HStack(spacing: 8) {
                        Text(file.file)
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(Theme.ink)
                            .lineLimit(2)
                        Spacer(minLength: 4)
                        if !file.time.isEmpty {
                            Text(Format.shortTime(file.time))
                                .font(.system(size: 10.5))
                                .foregroundColor(Theme.muted)
                        }
                        Button {
                            Haptic.tap()
                            Task { await today.archiveUnknown(file, api: session.api) }
                        } label: {
                            Image(systemName: "xmark")
                                .font(.system(size: 9, weight: .heavy))
                                .foregroundColor(Theme.muted)
                                .frame(width: 18, height: 18)
                                .background(Theme.lightButton)
                                .clipShape(Circle())
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.vertical, 2)
                }
            }
        }
    }

    private func reviewCard(_ data: TodayData) -> some View {
        Card {
            HStack(alignment: .top, spacing: 9) {
                Image(systemName: "eye.trianglebadge.exclamationmark")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(Theme.warn)
                    .padding(.top, 1)
                VStack(alignment: .leading, spacing: 3) {
                    Text("\(data.reviewCount) فاتورة محتاجة مراجعة")
                        .font(.system(size: 13.5, weight: .heavy))
                        .foregroundColor(Theme.warn)
                }
                Spacer(minLength: 0)
            }
        }
    }

    private func chips(_ companies: [TodayCompany]) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 7) {
                chip(title: "الكل", count: today.data?.count ?? 0, selected: today.company.isEmpty) {
                    today.company = ""
                }
                ForEach(companies) { company in
                    chip(title: company.name, count: company.count, selected: today.company == company.name) {
                        today.company = today.company == company.name ? "" : company.name
                    }
                }
            }
            .padding(.vertical, 1)
        }
    }

    private func chip(title: String, count: Int, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Text(title)
                    .font(.system(size: 12.5, weight: .bold))
                    .lineLimit(1)
                Text("\(count)")
                    .font(.system(size: 10.5, weight: .heavy))
                    .padding(.horizontal, 5)
                    .padding(.vertical, 1)
                    .background((selected ? Color.white : Theme.muted).opacity(0.22))
                    .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
            }
            .foregroundColor(selected ? .white : Theme.ink)
            .padding(.horizontal, 11)
            .padding(.vertical, 7)
            .background(selected ? Theme.accent : Theme.card)
            .clipShape(Capsule())
            .overlay(Capsule().stroke(selected ? Color.clear : Theme.line, lineWidth: 1))
        }
        .buttonStyle(.plain)
    }

    private var selectRow: some View {
        HStack(spacing: 9) {
            Button {
                Haptic.tap()
                if today.allVisibleSelected {
                    today.setAllVisible(false)
                } else {
                    today.selectUnprinted()
                }
            } label: {
                HStack(spacing: 7) {
                    CheckBox(on: today.allVisibleSelected)
                    Text(selectTitle)
                        .font(.system(size: 12.5, weight: .bold))
                        .foregroundColor(Theme.ink)
                }
            }
            .buttonStyle(.plain)
            .disabled(today.bulkSelectableCount == 0)
            .opacity(today.bulkSelectableCount == 0 ? 0.4 : 1)
            Spacer(minLength: 0)
            Text("المحدد: \(today.selectedCount)")
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(Theme.muted)
        }
        .padding(.horizontal, 2)
        .padding(.top, 2)
    }

    private var invoiceRows: some View {
        ForEach(today.visibleInvoices) { invoice in
            TodayInvoiceRow(invoice: invoice,
                            selected: today.selected.contains(invoice.number),
                            onToggle: { today.toggle(invoice.number) })
        }
    }

    private var printBar: some View {
        VStack(spacing: 0) {
            Divider().overlay(Theme.line)
            VStack(spacing: 8) {
                HStack(spacing: 8) {
                    Text("المحدد: \(today.selectedCount)")
                        .font(.system(size: 12.5, weight: .bold))
                        .foregroundColor(Theme.ink)
                    if today.selectedCount > 0 {
                        Text("· \(Format.money(today.selectedTotal)) ج")
                            .font(.system(size: 12.5, weight: .bold))
                            .foregroundColor(Theme.accent)
                    }
                    if today.selectedPrintedCount > 0 {
                        Text("· منها \(today.selectedPrintedCount) متطبع قبل كده")
                            .font(.system(size: 11.5, weight: .bold))
                            .foregroundColor(Theme.warn)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 4)
                    Button {
                        Haptic.tap()
                        showSizeMenu = true
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "doc.on.doc")
                                .font(.system(size: 10.5, weight: .bold))
                            Text(paperLabel(today.size))
                                .font(.system(size: 12, weight: .bold))
                                .lineLimit(1)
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
                    Task { await printAction() }
                } label: {
                    HStack(spacing: 6) {
                        if today.printing {
                            ProgressView()
                                .progressViewStyle(CircularProgressViewStyle(tint: .white))
                        } else {
                            Image(systemName: "printer.fill")
                                .font(.system(size: 14, weight: .bold))
                        }
                        Text(today.printing ? "ببعت للطابعة..." : printTitle)
                    }
                }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(printDisabled)
            }
            .padding(.horizontal, 14)
            .padding(.top, 8)
            .padding(.bottom, 6)
        }
        .background(Theme.bg)
    }

    /// «تحديد غير المطبوعة (n)» طول ما فيه حاجة ماتطبعتش، وإلا «تحديد الكل»
    private var selectTitle: String {
        if today.allVisibleSelected { return "إلغاء تحديد الكل" }
        return "تحديد غير المطبوعة (\(today.bulkSelectableCount))"
    }

    /// محدّد → «اطبع المحدد (n)»، ومفيش محدد → «اطبع اللي لسه (n)» بدوسة واحدة
    private var printTitle: String {
        if today.selectedCount > 0 { return "اطبع المحدد (\(today.selectedCount))" }
        if today.bulkSelectableCount > 0 { return "اطبع اللي لسه (\(today.bulkSelectableCount))" }
        return "اطبع المحدد"
    }

    private var printDisabled: Bool {
        today.printing || (today.selectedCount == 0 && today.bulkSelectableCount == 0)
    }

    private var onlineColor: Color {
        switch session.online {
        case .some(true): return Theme.good
        case .some(false): return Theme.bad
        case .none: return Theme.muted
        }
    }

    private func printAction() async {
        if today.selectedCount == 0 { today.selectUnprinted() }
        await printSelected()
    }

    private func refreshNow() async {
        guard let api = session.api else { return }
        Haptic.tap()
        await session.checkOnline()
        await today.load(api: api, quiet: true)
    }

    /// نبضة التحديث التلقائي: كل ١٠ ثواني طول ما الشاشة مفتوحة ومفيش شيت مفتوح
    private func tick() async {
        guard let api = session.api else { return }
        guard !today.printing, today.result == nil, !showSettings, !showDays, !showSizeMenu else { return }
        await session.checkOnline()
        await today.load(api: api, quiet: true)
    }

    // MARK: - أدوات

    private func dayText(_ raw: String) -> String {
        let parts = raw.split(separator: "-")
        if parts.count == 3 {
            return "\(Format.dayLabel(raw)) · \(parts[2])/\(parts[1])/\(parts[0])"
        }
        return raw.isEmpty ? "النهاردة" : raw
    }

    private var paperItems: [MenuSheetItem] {
        paperSizes.map { size in
            MenuSheetItem(id: size, title: paperLabel(size), icon: "doc.on.doc", isOn: size == today.size)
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

    private func load(quiet: Bool = false) async {
        guard let api = session.api else { return }
        await today.load(api: api, quiet: quiet)
    }

    private func printSelected() async {
        guard let api = session.api else { return }
        Haptic.tap()
        await today.printSelected(api: api)
        if today.result != nil { Haptic.success() } else if today.printError != nil { Haptic.error() }
    }
}

// MARK: - صف فاتورة في شاشة اليوم

struct TodayInvoiceRow: View {
    let invoice: TodayInvoice
    let selected: Bool
    let onToggle: () -> Void

    /// أهم حالة في الفاتورة، واحدة بس، عشان الصف يفضل مرتب على شاشة صغيرة
    @ViewBuilder
    private var statusTag: some View {
        if invoice.uncoded {
            Tag(text: "غير مكود", color: Theme.uncoded)
        } else if invoice.held {
            Tag(text: "محتجز", color: Theme.bad)
        } else if invoice.cancelled {
            Tag(text: "ملغية", color: Theme.muted)
        } else if invoice.printed && invoice.changedAfterPrint {
            Tag(text: "تم الطباعة · اتعدّلت", color: Theme.warn, icon: "checkmark")
        } else if invoice.printed {
            Tag(text: "تم الطباعة", color: Theme.good, icon: "checkmark")
        } else if !invoice.printedKnown {
            Tag(text: "؟", color: Theme.muted)
        }
    }

    var body: some View {
        Card(padding: 12) {
            HStack(alignment: .top, spacing: 10) {
                Button(action: onToggle) {
                    CheckBox(on: selected)
                }
                .buttonStyle(.plain)
                .disabled(invoice.held || invoice.cancelled)
                .opacity(invoice.held || invoice.cancelled ? 0.3 : 1)

                NavigationLink(value: invoice.number) {
                    VStack(alignment: .leading, spacing: 5) {
                        HStack(spacing: 7) {
                            NumberBadge(text: "#\(invoice.number)")
                            if !invoice.time.isEmpty {
                                Text(Format.shortTime(invoice.time))
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundColor(Theme.muted)
                            }
                            Spacer(minLength: 4)
                            Text("\(Format.money(invoice.total)) ج")
                                .font(.system(size: 14, weight: .heavy))
                                .foregroundColor(invoice.printed ? Theme.muted : Theme.accent)
                                .lineLimit(1)
                        }
                        Text(invoice.patient.isEmpty ? "بدون اسم" : invoice.patient)
                            .font(.system(size: 14, weight: .bold))
                            .foregroundColor(invoice.patient.isEmpty || invoice.printed ? Theme.muted : Theme.ink)
                            .lineLimit(1)
                            .truncationMode(.tail)
                        HStack(spacing: 5) {
                            statusTag
                            if !invoice.review.isEmpty { Tag(text: "راجع") }
                            if invoice.nameGuess { Tag(text: "اسم تقريبي", color: Theme.warn) }
                            if !invoice.printed && !invoice.held && !invoice.editedAt.isEmpty {
                                Tag(text: "اتعدّلت", color: Theme.warn)
                            }
                            if !invoice.printed && !invoice.held && invoice.auto && invoice.editedAt.isEmpty {
                                Tag(text: "تلقائي", color: Theme.accent)
                            }
                            Spacer(minLength: 0)
                        }
                        if !invoice.companyLine.isEmpty {
                            Text(invoice.companyLine)
                                .font(.system(size: 11.5, weight: .semibold))
                                .foregroundColor(Theme.muted)
                                .lineLimit(1)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .buttonStyle(.plain)
            }
        }
        .overlay(
            RoundedRectangle(cornerRadius: Theme.radius, style: .continuous)
                .stroke(Theme.uncoded.opacity(invoice.uncoded ? 0.55 : 0), lineWidth: 1.5)
        )
    }
}

// MARK: - نتيجة الطباعة

struct PrintResultView: View {
    let result: PrintResult
    var requestedSize: String = ""

    @Environment(\.dismiss) private var dismiss

    /// المقاس اللي طلبناه زي ما السيرفر رجّعه في requested، مش اللي اتبنى بيه الملف
    private var resultSize: String {
        if !result.requested.isEmpty { return PrintPrefs.label(result.requested) }
        if !requestedSize.isEmpty { return PrintPrefs.label(requestedSize) }
        return PrintPrefs.label(result.size)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    Card(padding: 18) {
                        VStack(spacing: 9) {
                            ZStack {
                                Circle()
                                    .fill(result.printed > 0 ? Theme.goodBG : Theme.badBG)
                                    .frame(width: 60, height: 60)
                                Image(systemName: result.printed > 0 ? "printer.fill" : "exclamationmark")
                                    .font(.system(size: 24, weight: .heavy))
                                    .foregroundColor(result.printed > 0 ? Theme.good : Theme.bad)
                            }
                            Text(result.printed > 0 ? "اتبعتت للطابعة" : "مفيش حاجة اتبعتت")
                                .font(.system(size: 16, weight: .heavy))
                                .foregroundColor(Theme.ink)
                            Text("\(result.printed) فاتورة" + (result.sheets > 0 ? " · \(result.sheets) ورقة" : ""))
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundColor(Theme.muted)
                            if !resultSize.isEmpty {
                                Text("المقاس: \(resultSize)")
                                    .font(.system(size: 12))
                                    .foregroundColor(Theme.muted)
                            }
                        }
                        .frame(maxWidth: .infinity)
                    }

                    if !result.missing.isEmpty {
                        Banner(kind: .bad, text: "مش موجودة على الكمبيوتر: \(numbersText(result.missing))")
                    }
                    if !result.held.isEmpty {
                        Banner(kind: .warn, text: "محتاجة تعديل (محتجزة) وماتطبعتش: \(numbersText(result.held))")
                    }
                    if !result.review.isEmpty {
                        Banner(kind: .warn, text: "محتاجة مراجعة قبل الطباعة: \(numbersText(result.review))")
                    }
                    if !result.message.isEmpty {
                        Banner(kind: .info, text: result.message)
                    }

                    Button {
                        dismiss()
                    } label: {
                        Text("تمام")
                    }
                    .buttonStyle(PrimaryButtonStyle())
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 14)
            }
            .background(Theme.bg.ignoresSafeArea())
            .navigationTitle("الطباعة")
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

    private func numbersText(_ numbers: [Int]) -> String {
        numbers.map { "#\($0)" }.joined(separator: " · ")
    }
}

// MARK: - قايمة الأيام

struct DaysSheet: View {
    let days: [DaySummary]
    let selected: String
    let onPick: (String) -> Void

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 8) {
                    if days.isEmpty {
                        EmptyCard(icon: "calendar", title: "مفيش أيام في السجل")
                    }
                    ForEach(days) { day in
                        Button {
                            onPick(day.date)
                            dismiss()
                        } label: {
                            HStack(spacing: 10) {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(day.label)
                                        .font(.system(size: 14, weight: .bold))
                                        .foregroundColor(Theme.ink)
                                    Text("\(day.count) فاتورة · \(Format.money(day.total)) ج")
                                        .font(.system(size: 11.5, weight: .semibold))
                                        .foregroundColor(Theme.muted)
                                }
                                Spacer(minLength: 0)
                                if !day.waitingText.isEmpty {
                                    Text(day.waitingText)
                                        .font(.system(size: 10.5, weight: .heavy))
                                        .foregroundColor(Theme.accent)
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 2)
                                        .background(Theme.accent.opacity(0.12))
                                        .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
                                }
                                if isPicked(day) {
                                    Image(systemName: "checkmark")
                                        .font(.system(size: 12, weight: .heavy))
                                        .foregroundColor(Theme.accent)
                                }
                            }
                            .padding(12)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Theme.card)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
            }
            .background(Theme.bg.ignoresSafeArea())
            .navigationTitle("الأيام")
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

    private func isPicked(_ day: DaySummary) -> Bool {
        if selected.isEmpty { return day.date == days.first?.date }
        return day.date == selected
    }
}
