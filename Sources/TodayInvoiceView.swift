import SwiftUI

struct TodayInvoiceView: View {
    let number: Int

    @EnvironmentObject var session: Session
    @EnvironmentObject var today: TodayStore

    @State private var detail: InvoiceDetail?
    @State private var showEdit = false
    @State private var savedNote: String?
    @State private var justUnheld = false
    @State private var error: String?
    @State private var loading = true
    @State private var share: ShareItem?
    @State private var busy = false
    @State private var note: String?
    @State private var noteKind: Banner.Kind = .info
    @State private var gate: ReviewGate?

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                if let savedNote = savedNote {
                    Banner(kind: .ok, text: savedNote)
                }
                if let note = note {
                    Banner(kind: noteKind, text: note)
                }
                if let error = error {
                    Banner(kind: .bad, text: error)
                    Button {
                        Task { await load() }
                    } label: {
                        Text("جرّب تاني")
                    }
                    .buttonStyle(SoftButtonStyle())
                }
                if loading && detail == nil {
                    SkeletonCard(lines: 3)
                    SkeletonCard(lines: 4)
                } else if let detail = detail {
                    headerCard(detail)
                    if detail.held { heldCard(detail) }
                    if justUnheld { unheldCard }
                    if detail.changedAfterPrint { reprintCard(detail) }
                    if !detail.review.isEmpty { reviewCard(detail) }
                    itemsCard(detail)
                    pdfButton(detail)
                }
            }
            .padding(.horizontal, 14)
            .padding(.top, 10)
            .padding(.bottom, 24)
        }
        .background(Theme.bg.ignoresSafeArea())
        .navigationTitle("فاتورة #\(number)")
        .navigationBarTitleDisplayMode(.inline)
        .refreshable {
            await load()
        }
        .task {
            await load()
        }
        .sheet(item: $share) { item in
            ShareSheet(items: [item.url])
        }
        .sheet(item: $gate) { gate in
            ReviewGateView(gate: gate) {
                Task { await reprint(confirm: true) }
            }
        }
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                if detail != nil {
                    Button("تعديل") {
                        showEdit = true
                    }
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(Theme.accent)
                }
            }
        }
        .navigationDestination(isPresented: $showEdit) {
            if let detail = detail {
                EditInvoiceView(number: number, detail: detail) { updated in
                    handleSaved(updated)
                }
            }
        }
    }

    // MARK: - الأجزاء

    private func headerCard(_ detail: InvoiceDetail) -> some View {
        Card {
            VStack(alignment: .leading, spacing: 7) {
                HStack(spacing: 7) {
                    NumberBadge(text: "#\(detail.number == 0 ? number : detail.number)")
                    if detail.printed {
                        Tag(text: detail.printedTag,
                            color: detail.changedAfterPrint ? Theme.warn : Theme.good,
                            icon: "checkmark")
                    }
                    if detail.isEdited { Tag(text: "اتعدّلت", color: Theme.warn) }
                    if !detail.review.isEmpty { Tag(text: "راجع") }
                    Spacer(minLength: 0)
                }
                HStack(spacing: 6) {
                    Text(detail.patient.isEmpty ? "بدون اسم" : detail.patient)
                        .font(.system(size: 16, weight: .heavy))
                        .foregroundColor(detail.patient.isEmpty ? Theme.muted : Theme.ink)
                        .lineLimit(2)
                    Spacer(minLength: 0)
                    Text("\(Format.money(detail.total)) ج")
                        .font(.system(size: 17, weight: .heavy))
                        .foregroundColor(Theme.accent)
                }
                if !detail.company.isEmpty || !detail.subCompany.isEmpty {
                    Text(companyLine(detail))
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundColor(Theme.muted)
                }
                HStack(spacing: 10) {
                    if !detail.time.isEmpty {
                        Text(Format.shortTime(detail.time))
                            .font(.system(size: 11.5))
                            .foregroundColor(Theme.muted)
                    }
                    if !detail.date.isEmpty {
                        Text(detail.date)
                            .font(.system(size: 11.5))
                            .foregroundColor(Theme.muted)
                    }
                }
                if !detail.approvalNo.isEmpty || !detail.cardNo.isEmpty {
                    HStack(spacing: 10) {
                        if !detail.approvalNo.isEmpty {
                            Text("موافقة \(detail.approvalNo)")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundColor(Theme.muted)
                                .environment(\.layoutDirection, .leftToRight)
                        }
                        if !detail.cardNo.isEmpty {
                            Text("كارت \(detail.cardNo)")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundColor(Theme.muted)
                                .environment(\.layoutDirection, .leftToRight)
                        }
                    }
                }
                if !detail.exists {
                    Banner(kind: .warn, text: "ملف الـ PDF مش موجود على الكمبيوتر.")
                        .padding(.top, 3)
                }
            }
        }
    }

    private func heldCard(_ detail: InvoiceDetail) -> some View {
        Card {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 6) {
                    Image(systemName: "lock.fill")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(Theme.bad)
                    Text("محتجزة، مش هتتطبع")
                        .font(.system(size: 14, weight: .heavy))
                        .foregroundColor(Theme.bad)
                    Spacer(minLength: 0)
                }
                Text("فيها سطر «مبيعات غير مشفّرة»، مش هتتطبع.")
                    .font(.system(size: 12))
                    .foregroundColor(Theme.ink.opacity(0.85))
                    .fixedSize(horizontal: false, vertical: true)
                ForEach(detail.heldLines) { line in
                    HStack(alignment: .top, spacing: 6) {
                        Image(systemName: "circle.fill")
                            .font(.system(size: 4))
                            .foregroundColor(Theme.bad)
                            .padding(.top, 6)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(line.name)
                                .font(.system(size: 12.5, weight: .bold))
                                .foregroundColor(Theme.ink)
                                .lineLimit(2)
                            if !line.detailText.isEmpty {
                                Text(line.detailText)
                                    .font(.system(size: 11))
                                    .foregroundColor(Theme.muted)
                            }
                        }
                        Spacer(minLength: 0)
                    }
                }
                Button {
                    Haptic.tap()
                    showEdit = true
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "square.and.pencil")
                            .font(.system(size: 13, weight: .bold))
                        Text("عدّلها")
                    }
                }
                .buttonStyle(SoftButtonStyle())
            }
        }
        .overlay(
            RoundedRectangle(cornerRadius: Theme.radius, style: .continuous)
                .stroke(Theme.bad.opacity(0.4), lineWidth: 1.5)
        )
    }

    private var unheldCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 6) {
                    Image(systemName: "lock.open.fill")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(Theme.good)
                    Text("اتشالت الحجز، بقت جاهزة للطباعة")
                        .font(.system(size: 13.5, weight: .heavy))
                        .foregroundColor(Theme.good)
                    Spacer(minLength: 0)
                }
                Button {
                    Task { await reprint() }
                } label: {
                    HStack(spacing: 6) {
                        if busy {
                            ProgressView()
                                .progressViewStyle(CircularProgressViewStyle(tint: Theme.ink))
                        } else {
                            Image(systemName: "printer.fill")
                                .font(.system(size: 13, weight: .bold))
                        }
                        Text("اطبعها دلوقتي (A4)")
                    }
                }
                .buttonStyle(SoftButtonStyle())
                .disabled(busy)
            }
        }
    }

    private func reprintCard(_ detail: InvoiceDetail) -> some View {
        Card {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 6) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(Theme.warn)
                    Text("اتعدّلت بعد الطباعة")
                        .font(.system(size: 13.5, weight: .heavy))
                        .foregroundColor(Theme.warn)
                    Spacer(minLength: 0)
                }
                Text("الورقة اللي طلعت قبل التعديل مش فيها التغيير.")
                    .font(.system(size: 12))
                    .foregroundColor(Theme.ink.opacity(0.85))
                    .fixedSize(horizontal: false, vertical: true)
                Button {
                    Task { await reprint() }
                } label: {
                    HStack(spacing: 6) {
                        if busy {
                            ProgressView()
                                .progressViewStyle(CircularProgressViewStyle(tint: Theme.ink))
                        } else {
                            Image(systemName: "printer.fill")
                                .font(.system(size: 13, weight: .bold))
                        }
                        Text("اطبعها تاني (\(PrintPrefs.label(PrintPrefs.size)))")
                    }
                }
                .buttonStyle(SoftButtonStyle())
                .disabled(busy)
            }
        }
    }

    private func reviewCard(_ detail: InvoiceDetail) -> some View {
        Card {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 6) {
                    Image(systemName: "eye.trianglebadge.exclamationmark")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(Theme.warn)
                    Text("حقول محتاجة مراجعة")
                        .font(.system(size: 13.5, weight: .heavy))
                        .foregroundColor(Theme.warn)
                    Spacer(minLength: 0)
                }
                ForEach(detail.review) { field in
                    HStack(spacing: 7) {
                        Image(systemName: "circle.fill")
                            .font(.system(size: 5))
                            .foregroundColor(Theme.warn)
                        Text(field.label)
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundColor(Theme.ink)
                        if !field.kind.isEmpty {
                            Text(field.kind)
                                .font(.system(size: 10.5, weight: .semibold))
                                .foregroundColor(Theme.muted)
                        }
                        Spacer(minLength: 0)
                    }
                }
            }
        }
    }

    private func itemsCard(_ detail: InvoiceDetail) -> some View {
        Card(padding: 12) {
            VStack(spacing: 0) {
                HStack(spacing: 4) {
                    Text("الصنف").frame(maxWidth: .infinity, alignment: .leading)
                    Text("كمية").frame(width: 38)
                    Text("سعر").frame(width: 56)
                    Text("قيمة").frame(width: 60)
                }
                .font(.system(size: 10.5, weight: .bold))
                .foregroundColor(Theme.muted)
                .padding(.vertical, 7)

                Divider().overlay(Theme.line)

                if detail.items.isEmpty {
                    Text("مفيش أصناف في الفاتورة")
                        .font(.system(size: 12.5))
                        .foregroundColor(Theme.muted)
                        .padding(.vertical, 16)
                } else {
                    ForEach(detail.items) { item in
                        HStack(alignment: .top, spacing: 4) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(item.name)
                                    .font(.system(size: 12.5, weight: .semibold))
                                    .foregroundColor(Theme.ink)
                                    .lineLimit(2)
                                if !item.type.isEmpty {
                                    Text(item.type)
                                        .font(.system(size: 10))
                                        .foregroundColor(Theme.muted)
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            Text(item.qty)
                                .frame(width: 38)
                            Text(Format.money(item.price))
                                .frame(width: 56)
                            Text(Format.money(item.total))
                                .frame(width: 60)
                        }
                        .font(.system(size: 11.5))
                        .foregroundColor(Theme.ink.opacity(0.9))
                        .padding(.vertical, 7)
                        Divider().overlay(Theme.line.opacity(0.7))
                    }
                }

                HStack {
                    Text("الإجمالي")
                        .font(.system(size: 13.5, weight: .bold))
                        .foregroundColor(Theme.ink)
                    Spacer(minLength: 0)
                    Text("\(Format.money(detail.total)) ج")
                        .font(.system(size: 16, weight: .heavy))
                        .foregroundColor(Theme.accent)
                }
                .padding(.top, 10)
            }
        }
    }

    private func pdfButton(_ detail: InvoiceDetail) -> some View {
        Button {
            Task { await openPDF() }
        } label: {
            HStack(spacing: 6) {
                if busy {
                    ProgressView()
                        .progressViewStyle(CircularProgressViewStyle(tint: Theme.ink))
                } else {
                    Image(systemName: "doc.richtext")
                        .font(.system(size: 14, weight: .bold))
                }
                Text("عرض الـ PDF")
            }
        }
        .buttonStyle(GhostButtonStyle())
        .disabled(busy || !detail.exists)
    }

    // MARK: - أدوات

    private func companyLine(_ detail: InvoiceDetail) -> String {
        if detail.subCompany.isEmpty || detail.subCompany == detail.company { return detail.company }
        if detail.company.isEmpty { return detail.subCompany }
        return "\(detail.company) · \(detail.subCompany)"
    }

    private func load() async {
        guard let api = session.api else { return }
        loading = true
        do {
            detail = try await api.invoiceDetail(number)
            error = nil
        } catch {
            let text = session.message(for: error)
            self.error = text
        }
        loading = false
    }

    private func handleSaved(_ updated: InvoiceDetail) {
        let wasHeld = detail?.held ?? false
        detail = updated
        note = nil
        justUnheld = wasHeld && !updated.held
        savedNote = justUnheld
            ? "اتحفظ التعديل، والحجز اتشال."
            : (updated.changedAfterPrint
               ? "اتحفظ التعديل."
               : "اتحفظ التعديل.")
        Task {
            if let api = session.api {
                await today.load(api: api, quiet: true)
            }
        }
    }

    private func reprint(confirm: Bool? = false) async {
        guard let api = session.api else { return }
        busy = true
        note = nil
        savedNote = nil
        do {
            let message = try await api.printInvoice(number, size: PrintPrefs.size, confirm: confirm)
            noteKind = .ok
            note = message
            Haptic.success()
            justUnheld = false
            if let fresh = try? await api.invoiceDetail(number) {
                detail = fresh
            }
            await today.load(api: api, quiet: true)
        } catch let err as ApiError where err.code == "review_confirm" {
            gate = ReviewGate(json: err.payload)
        } catch {
            noteKind = .bad
            note = session.message(for: error)
            Haptic.error()
        }
        busy = false
    }

    private func openPDF() async {
        guard let api = session.api else { return }
        busy = true
        do {
            let data = try await api.pdf(number)
            let url = FileManager.default.temporaryDirectory
                .appendingPathComponent("invoice-\(number).pdf")
            try data.write(to: url, options: .atomic)
            share = ShareItem(url: url)
            note = nil
        } catch let apiError as ApiError where apiError.status == 404 || apiError.code == "not_found" {
            // الملف مش موجود على الكمبيوتر: بنشيل الزرار بدل ما يفضل يفشل كل مرة
            if var fresh = detail {
                fresh.exists = false
                detail = fresh
            }
            noteKind = .bad
            note = "ملف الـ PDF مش موجود على الكمبيوتر."
        } catch {
            noteKind = .bad
            note = session.message(for: error)
        }
        busy = false
    }
}
