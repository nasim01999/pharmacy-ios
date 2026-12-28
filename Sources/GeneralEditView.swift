import SwiftUI

struct GeneralEditView: View {
    let ticketID: Int

    @EnvironmentObject var session: Session
    @EnvironmentObject var store: InvoicesStore
    @EnvironmentObject var router: Router
    @EnvironmentObject var today: TodayStore

    @State private var detail: TicketDetail?
    @State private var rows: [GeneralRow] = []
    @State private var client = ""
    @State private var size = "A4"
    @State private var busy = false
    @State private var error: String?
    @State private var alertText: String?
    @State private var duplicate: DuplicateInfo?
    @State private var duplicatePrint = true
    @State private var showDuplicate = false
    @State private var loadedOnce = false

    private struct SizeOption: Identifiable {
        var id: String { value }
        let value: String
        let title: String
    }

    private let sizes: [SizeOption] = [
        SizeOption(value: "A4", title: "A4"),
        SizeOption(value: "A5", title: "A5"),
        SizeOption(value: "A5_ON_A4", title: "A5/A4"),
        SizeOption(value: "RECEIPT", title: "إيصال")
    ]

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                summaryCard
                if let error = error {
                    Banner(kind: .bad, text: error)
                    Button {
                        Task { await load(force: true) }
                    } label: {
                        Text("جرّب تاني")
                    }
                    .buttonStyle(SoftButtonStyle())
                }
                clientCard
                rowsSection
                addRowButton
            }
            .padding(.horizontal, 14)
            .padding(.top, 10)
            .padding(.bottom, 24)
        }
        .background(Theme.bg.ignoresSafeArea())
        .scrollDismissesKeyboard(.interactively)
        .navigationTitle("صفحة General")
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom) { bottomBar }
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("تم") { hideKeyboard() }
                    .font(.system(size: 15, weight: .bold))
            }
        }
        .alert("مش ناقص غير كده", isPresented: Binding(get: { self.alertText != nil },
                                                    set: { if !$0 { self.alertText = nil } })) {
            Button("تمام", role: .cancel) { alertText = nil }
        } message: {
            Text(alertText ?? "")
        }
        .confirmationDialog("فاتورة مكررة", isPresented: $showDuplicate, titleVisibility: .visible) {
            Button("كمّل واعملها") {
                let shouldPrint = duplicatePrint
                duplicate = nil
                Task { await submit(print: shouldPrint, confirm: true) }
            }
            Button("رجّع", role: .cancel) { duplicate = nil }
        } message: {
            Text(duplicateText)
        }
        .task {
            await load()
        }
    }

    // MARK: - الكروت

    private var summaryCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    NumberBadge(text: "Fly #\(detail?.head.id ?? ticketID)")
                    if detail?.head.isReturn == true { Tag(text: "مرتجع") }
                    if detail?.isTwin == true { Tag(text: "أصل + صورة", color: Theme.accent) }
                    Spacer(minLength: 0)
                }
                if let memo = detail?.memo, !memo.isEmpty {
                    Text("ملاحظة: \(memo)")
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundColor(Theme.warn)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    private var clientCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 6) {
                FieldLabel(text: "اسم العميل")
                TextField("اسم العميل على الفاتورة", text: $client)
                    .font(.system(size: 15, weight: .semibold))
                    .autocorrectionDisabled(true)
                    .padding(11)
                    .background(Theme.bg)
                    .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                            .stroke(Theme.line, lineWidth: 1)
                    )
                FieldLabel(text: "مقاس الورق")
                    .padding(.top, 4)
                Picker("مقاس الورق", selection: $size) {
                    ForEach(sizes) { item in
                        Text(item.title).tag(item.value)
                    }
                }
                .pickerStyle(.segmented)
            }
        }
    }

    private var rowsSection: some View {
        VStack(spacing: 9) {
            HStack {
                SectionLabel(text: "الأصناف")
                Text("\(rows.count)")
                    .font(.system(size: 11, weight: .heavy))
                    .foregroundColor(Theme.muted)
            }
            ForEach($rows) { $row in
                RowEditor(row: $row,
                          index: (rows.firstIndex(where: { $0.id == row.id }) ?? 0) + 1,
                          units: session.units,
                          onDelete: { remove(row.id) })
            }
        }
    }

    private var addRowButton: some View {
        Button {
            Haptic.tap()
            rows.append(GeneralRow())
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "plus.circle.fill")
                    .font(.system(size: 15, weight: .bold))
                Text("إضافة صنف")
            }
        }
        .buttonStyle(GhostButtonStyle())
    }

    private var bottomBar: some View {
        VStack(spacing: 0) {
            Divider().overlay(Theme.line)
            VStack(spacing: 9) {
                HStack {
                    Text("الإجمالي")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(Theme.ink)
                    Spacer(minLength: 0)
                    Text("\(Format.money(grandTotal)) ج")
                        .font(.system(size: 19, weight: .heavy))
                        .foregroundColor(Theme.accent)
                }
                HStack(spacing: 9) {
                    Button {
                        Task { await submit(print: true) }
                    } label: {
                        HStack(spacing: 6) {
                            if busy {
                                ProgressView()
                                    .progressViewStyle(CircularProgressViewStyle(tint: .white))
                            } else {
                                Image(systemName: "printer.fill")
                                    .font(.system(size: 14, weight: .bold))
                            }
                            Text(busy ? "شغّال..." : "اطبع الفاتورة")
                        }
                    }
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled(busy)

                    Button {
                        Task { await submit(print: false) }
                    } label: {
                        Text("إنشاء بدون طباعة")
                    }
                    .buttonStyle(SoftButtonStyle())
                    .disabled(busy)
                }
            }
            .padding(.horizontal, 14)
            .padding(.top, 9)
            .padding(.bottom, 6)
        }
        .background(Theme.bg)
    }

    // MARK: - حسابات

    private var grandTotal: Double {
        rows.reduce(0) { $0 + $1.lineTotal }
    }

    private func remove(_ id: UUID) {
        rows.removeAll { $0.id == id }
        if rows.isEmpty { rows.append(GeneralRow()) }
    }

    // MARK: - التحميل والإنشاء

    private func load(force: Bool = false) async {
        guard force || !loadedOnce, let api = session.api else { return }
        loadedOnce = true
        do {
            let fresh = try await store.ticket(api: api, id: ticketID)
            detail = fresh
            client = fresh.clientDefault
            rows = fresh.rows.isEmpty ? [GeneralRow()] : fresh.rows
            error = nil
        } catch let err {
            error = session.message(for: err)
        }
    }

    private var duplicateText: String {
        var text = "الفاتورة دي معمولة قبل كده"
        if let duplicate = duplicate, !duplicate.isEmpty {
            if duplicate.number > 0 { text += ": #\(duplicate.number)" }
            if !duplicate.patient.isEmpty { text += " · \(duplicate.patient)" }
            if !duplicate.time.isEmpty { text += " · \(Format.shortTime(duplicate.time))" }
        }
        text += ". لو كمّلت هتتعمل فاتورة تانية."
        return text
    }

    private func submit(print doPrint: Bool, confirm: Bool = false) async {
        guard !busy, let api = session.api else { return }
        hideKeyboard()
        var payload: [[String: Any]] = []
        for row in rows {
            let name = row.name.trimmingCharacters(in: .whitespacesAndNewlines)
            let price = row.price.trimmingCharacters(in: .whitespacesAndNewlines)
            if name.isEmpty && price.isEmpty { continue }
            if name.isEmpty {
                alertText = "فيه صنف من غير اسم. اكتب اسمه أو امسحه."
                return
            }
            if Format.number(price) <= 0 {
                alertText = "فيه صنف من غير سعر: \(name)"
                return
            }
            payload.append(row.payload)
        }
        if payload.isEmpty {
            alertText = "مفيش أصناف في الفاتورة."
            return
        }
        busy = true
        error = nil
        Haptic.tap()
        do {
            let made = try await api.createInvoice(ticketID: ticketID,
                                                   rows: payload,
                                                   client: client.trimmingCharacters(in: .whitespacesAndNewlines),
                                                   print: doPrint,
                                                   size: size,
                                                   confirmDuplicate: confirm)
            store.remember(made)
            store.invalidate(ticketID)
            busy = false
            Haptic.success()
            // الفاتورة الجديدة بتغيّر شاشة اليوم وقايمة المذكرات
            await today.load(api: api, quiet: true)
            await store.loadMemos(api: api, quiet: true)
            await store.loadAccounts(api: api)
            await session.loadItems(force: true)
            router.path = [.done(made.number)]
        } catch {
            busy = false
            Haptic.error()
            if let err = error as? ApiError, err.status == 409 || err.code == "duplicate_invoice" {
                // حارس التكرار: بنسأله قبل ما نعمل نسخة تانية
                duplicate = DuplicateInfo(json: jObj(err.payload["duplicate"]))
                duplicatePrint = doPrint
                showDuplicate = true
            } else {
                self.error = session.message(for: error)
            }
        }
    }
}

// MARK: - صف واحد في صفحة التعديل

struct RowEditor: View {
    @Binding var row: GeneralRow
    let index: Int
    let units: [String]
    let onDelete: () -> Void

    @EnvironmentObject private var session: Session
    @State private var showUnits = false
    @FocusState private var focus: Field?

    private enum Field: Hashable {
        case name
        case qty
    }

    /// اقتراحات من أصناف الكمبيوتر: من حرفين، فلترة محلية، ومفيش اقتراح لو الاسم مطابق بالظبط
    private var suggestions: [ItemSuggestion] {
        let query = ItemSuggestion.searchKey(row.name)
        guard query.count >= 2 else { return [] }
        if session.items.contains(where: { $0.key == query }) { return [] }
        var out: [ItemSuggestion] = []
        for item in session.items where item.key.contains(query) {
            out.append(item)
            if out.count >= 8 { break }
        }
        return out
    }

    private var unitItems: [MenuSheetItem] {
        units.map { unit in
            MenuSheetItem(id: unit, title: unit, isOn: unit == row.type)
        }
    }

    var body: some View {
        Card(padding: 11) {
            VStack(alignment: .leading, spacing: 9) {
                HStack(spacing: 8) {
                    Text("\(index)")
                        .font(.system(size: 11, weight: .heavy))
                        .foregroundColor(Theme.muted)
                        .frame(width: 24, height: 22)
                        .background(Color(hex: 0xF1F5F7))
                        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                    TextField("اسم الصنف", text: $row.name)
                        .font(.system(size: 14.5, weight: .bold))
                        .autocorrectionDisabled(true)
                        .focused($focus, equals: .name)
                    Button {
                        Haptic.tap()
                        onDelete()
                    } label: {
                        Image(systemName: "trash")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(Theme.bad)
                            .padding(7)
                            .background(Theme.badBG)
                            .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }

                if !suggestions.isEmpty {
                    VStack(spacing: 0) {
                        ForEach(suggestions) { item in
                            Button {
                                Haptic.tap()
                                row.name = item.name
                                if item.price > 0 {
                                    row.price = Format.clean(Format.money(item.price))
                                }
                                focus = .qty
                            } label: {
                                HStack(spacing: 8) {
                                    Text(item.name)
                                        .font(.system(size: 13.5, weight: .semibold))
                                        .foregroundColor(Theme.ink)
                                        .lineLimit(1)
                                    Spacer(minLength: 6)
                                    Text("\(Format.money(item.price)) ج")
                                        .font(.system(size: 12.5, weight: .bold))
                                        .foregroundColor(Theme.accent)
                                }
                                .padding(.horizontal, 10)
                                .padding(.vertical, 8)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            if item.id != (suggestions.last?.id ?? "") {
                                Divider().overlay(Theme.line)
                            }
                        }
                    }
                    .background(Theme.card)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .stroke(Theme.line, lineWidth: 1)
                    )
                }

                HStack(alignment: .bottom, spacing: 8) {
                    VStack(alignment: .leading, spacing: 4) {
                        FieldLabel(text: "الكمية")
                        numberField($row.qty)
                            .frame(width: 66)
                            .focused($focus, equals: .qty)
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        FieldLabel(text: "النوع")
                        Button {
                            Haptic.tap()
                            showUnits = true
                        } label: {
                            HStack(spacing: 4) {
                                Text(row.type)
                                    .font(.system(size: 13.5, weight: .semibold))
                                    .foregroundColor(Theme.ink)
                                    .lineLimit(1)
                                Image(systemName: "chevron.down")
                                    .font(.system(size: 9, weight: .bold))
                                    .foregroundColor(Theme.muted)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 10)
                            .background(Theme.bg)
                            .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 11, style: .continuous)
                                    .stroke(Theme.line, lineWidth: 1)
                            )
                        }
                        .buttonStyle(.plain)
                        .sheet(isPresented: $showUnits) {
                            MenuSheet(title: "النوع", items: unitItems) { picked in
                                row.type = picked
                            }
                        }
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        FieldLabel(text: "سعر الوحدة")
                        numberField($row.price)
                            .frame(width: 86)
                    }
                }

                HStack {
                    Text("إجمالي الصنف")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundColor(Theme.muted)
                    Spacer(minLength: 0)
                    Text(Format.money(row.lineTotal))
                        .font(.system(size: 13, weight: .heavy))
                        .foregroundColor(Theme.ink)
                }
                .padding(.top, 1)
            }
        }
    }

    private func numberField(_ text: Binding<String>) -> some View {
        TextField("0", text: text)
            .font(.system(size: 14, weight: .semibold))
            .keyboardType(.decimalPad)
            .multilineTextAlignment(.leading)
            .padding(.horizontal, 9)
            .padding(.vertical, 10)
            .background(Theme.bg)
            .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .stroke(Theme.line, lineWidth: 1)
            )
    }
}
