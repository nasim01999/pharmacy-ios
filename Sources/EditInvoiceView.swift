import SwiftUI

/// تعديل فاتورة: اسم المريض والأصناف. بيتبعت للسيرفر اللي اتغيّر بس.
struct EditInvoiceView: View {
    let number: Int
    let original: InvoiceDetail
    var onSaved: (InvoiceDetail) -> Void

    @EnvironmentObject var session: Session
    @Environment(\.dismiss) private var dismiss

    @State private var patient: String
    @State private var rows: [GeneralRow]
    @State private var saving = false
    @State private var problems: [EditProblem] = []
    @State private var errorText: String?
    @State private var showLeave = false

    init(number: Int, detail: InvoiceDetail, onSaved: @escaping (InvoiceDetail) -> Void) {
        self.number = number
        self.original = detail
        self.onSaved = onSaved
        let start = detail.items.map { GeneralRow(item: $0) }
        _patient = State(initialValue: detail.patient)
        _rows = State(initialValue: start.isEmpty ? [GeneralRow()] : start)
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 11) {
                if original.held { heldNote }
                if original.printed { printedNote }
                if let errorText = errorText {
                    Banner(kind: .bad, text: errorText)
                }
                patientCard
                rowsSection
                addButton
            }
            .padding(.horizontal, 14)
            .padding(.top, 10)
            .padding(.bottom, 20)
        }
        .background(Theme.bg.ignoresSafeArea())
        .scrollDismissesKeyboard(.interactively)
        .navigationTitle("تعديل #\(number)")
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(true)
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                Button("إلغاء") {
                    hideKeyboard()
                    if dirty { showLeave = true } else { dismiss() }
                }
                .font(.system(size: 15, weight: .semibold))
                .foregroundColor(Theme.accent)
            }
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("تم") { hideKeyboard() }
                    .font(.system(size: 15, weight: .bold))
            }
        }
        .safeAreaInset(edge: .bottom) { saveBar }
        .alert("فيه تعديلات مش محفوظة", isPresented: $showLeave) {
            Button("كمّل تعديل", role: .cancel) { }
            Button("اترك", role: .destructive) { dismiss() }
        } message: {
            Text("لو خرجت دلوقتي التعديلات هتضيع.")
        }
    }

    // MARK: - الأجزاء

    private var heldNote: some View {
        Card {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    Image(systemName: "lock.fill")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(Theme.bad)
                    Text("الفاتورة دي محتجزة")
                        .font(.system(size: 13.5, weight: .heavy))
                        .foregroundColor(Theme.bad)
                    Spacer(minLength: 0)
                }
                Text("فيها سطر «مبيعات غير مشفّرة»، مش هتتطبع.")
                    .font(.system(size: 12))
                    .foregroundColor(Theme.ink.opacity(0.85))
                    .fixedSize(horizontal: false, vertical: true)
                ForEach(original.heldLines) { line in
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
            }
        }
        .overlay(
            RoundedRectangle(cornerRadius: Theme.radius, style: .continuous)
                .stroke(Theme.bad.opacity(0.4), lineWidth: 1.5)
        )
    }

    private var printedNote: some View {
        Banner(kind: .warn, text: printedNoteText)
    }

    private var printedNoteText: String {
        let clock = Format.clock(original.printedAt)
        let when = clock.isEmpty ? "الفاتورة دي اتطبعّت قبل كده." : "الفاتورة دي اتطبعّت الساعة \(clock)."
        return when + " الورقة اللي في إيدك هتفضل زي ما هي، وتقدر تطبعها تاني بعد الحفظ."
    }

    private var patientCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 6) {
                FieldLabel(text: "اسم المريض")
                TextField("اسم المريض على الفاتورة", text: $patient)
                    .font(.system(size: 15, weight: .semibold))
                    .autocorrectionDisabled(true)
                    .padding(11)
                    .background(Theme.bg)
                    .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                            .stroke(patientProblem == nil ? Theme.line : Theme.bad, lineWidth: 1.4)
                    )
                if let problem = patientProblem {
                    Text(problem)
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundColor(Theme.bad)
                }
                if !original.company.isEmpty || !original.subCompany.isEmpty {
                    Text("الشركة: \(companyLine)")
                        .font(.system(size: 11))
                        .foregroundColor(Theme.muted)
                }
            }
        }
    }

    private var rowsSection: some View {
        VStack(spacing: 9) {
            HStack {
                SectionLabel(text: "الأصناف")
                Text("\(filledRows.count)")
                    .font(.system(size: 11, weight: .heavy))
                    .foregroundColor(Theme.muted)
            }
            ForEach($rows) { $row in
                VStack(spacing: 4) {
                    RowEditor(row: $row,
                              index: indexNumber(of: row.id),
                              units: session.units,
                              onDelete: { remove(row.id) })
                    ForEach(problemsFor(row.id)) { problem in
                        HStack(alignment: .top, spacing: 5) {
                            Image(systemName: "exclamationmark.circle.fill")
                                .font(.system(size: 10, weight: .bold))
                                .padding(.top, 2)
                            Text(problem.displayText)
                                .font(.system(size: 11.5, weight: .semibold))
                                .fixedSize(horizontal: false, vertical: true)
                            Spacer(minLength: 0)
                        }
                        .foregroundColor(Theme.bad)
                        .padding(.horizontal, 6)
                    }
                }
            }
        }
    }

    private var addButton: some View {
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

    private var saveBar: some View {
        VStack(spacing: 0) {
            Divider().overlay(Theme.line)
            VStack(spacing: 8) {
                HStack {
                    Text("الإجمالي")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(Theme.ink)
                    Spacer(minLength: 0)
                    Text("\(Format.money(grandTotal)) ج")
                        .font(.system(size: 18, weight: .heavy))
                        .foregroundColor(Theme.accent)
                }
                Button {
                    Task { await save() }
                } label: {
                    HStack(spacing: 6) {
                        if saving {
                            ProgressView()
                                .progressViewStyle(CircularProgressViewStyle(tint: .white))
                        } else {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.system(size: 14, weight: .bold))
                        }
                        Text(saving ? "بحفظ..." : "حفظ التعديل")
                    }
                }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(!dirty || saving)
            }
            .padding(.horizontal, 14)
            .padding(.top, 8)
            .padding(.bottom, 6)
        }
        .background(Theme.bg)
    }

    // MARK: - حسابات

    /// الصفوف اللي فيها أي حاجة (الصف الفاضي خالص بيتشال)
    private var filledRows: [GeneralRow] {
        rows.filter {
            !($0.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
              && $0.price.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
    }

    private var grandTotal: Double {
        filledRows.reduce(0) { $0 + $1.lineTotal }
    }

    private var companyLine: String {
        if original.subCompany.isEmpty || original.subCompany == original.company { return original.company }
        if original.company.isEmpty { return original.subCompany }
        return "\(original.company) · \(original.subCompany)"
    }

    private var originalRows: [GeneralRow] {
        original.items.map { GeneralRow(item: $0) }
    }

    private func signature(_ list: [GeneralRow]) -> String {
        list.map {
            let name = $0.name.trimmingCharacters(in: .whitespacesAndNewlines)
            return "\(name)|\(Format.number($0.qty))|\($0.type)|\(Format.number($0.price))"
        }
        .joined(separator: "\n")
    }

    private var patientChanged: Bool {
        patient.trimmingCharacters(in: .whitespacesAndNewlines)
            != original.patient.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var rowsChanged: Bool {
        signature(filledRows) != signature(originalRows)
    }

    private var dirty: Bool { patientChanged || rowsChanged }

    /// رقم السطر زي ما هيتبعت للسيرفر (1-based على الصفوف اللي فيها حاجة)
    private func indexNumber(of id: UUID) -> Int {
        (filledRows.firstIndex(where: { $0.id == id }) ?? 0) + 1
    }

    private var patientProblem: String? {
        problems.first { $0.row == 0 && ($0.field == "patient" || $0.field.isEmpty) }?.message
    }

    private func problemsFor(_ id: UUID) -> [EditProblem] {
        let rowNumber = indexNumber(of: id)
        return problems.filter { $0.row == rowNumber && !$0.message.isEmpty }
    }

    private func remove(_ id: UUID) {
        rows.removeAll { $0.id == id }
        if rows.isEmpty { rows.append(GeneralRow()) }
        problems = []
        errorText = nil
    }

    // MARK: - الحفظ

    private func validate() -> [EditProblem] {
        var found: [EditProblem] = []
        // الاسم مطلوب بس لو كان موجود أصلاً أو اتغيّر — مش بنمنعه يعدّل الأصناف بس
        let nameNow = patient.trimmingCharacters(in: .whitespacesAndNewlines)
        let nameBefore = original.patient.trimmingCharacters(in: .whitespacesAndNewlines)
        if nameNow.isEmpty && (patientChanged || !nameBefore.isEmpty) {
            var problem = EditProblem()
            problem.field = "patient"
            problem.message = "اسم المريض مطلوب"
            found.append(problem)
        }
        let list = filledRows
        if list.isEmpty {
            var problem = EditProblem()
            problem.field = "items"
            problem.message = "الفاتورة لازم يكون فيها صنف واحد على الأقل"
            found.append(problem)
        }
        for (index, row) in list.enumerated() {
            let rowNumber = index + 1
            if row.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                var problem = EditProblem()
                problem.row = rowNumber
                problem.field = "name"
                problem.message = "اكتب اسم الصنف"
                found.append(problem)
            }
            if row.quantityInvalid {
                var problem = EditProblem()
                problem.row = rowNumber
                problem.field = "qty"
                problem.message = "الكمية لازم تكون أكبر من صفر"
                found.append(problem)
            }
            if !(Format.number(row.price) > 0) {
                var problem = EditProblem()
                problem.row = rowNumber
                problem.field = "price"
                problem.message = "السعر لازم يكون أكبر من صفر"
                found.append(problem)
            }
        }
        return found
    }

    private func save() async {
        guard let api = session.api, !saving else { return }
        hideKeyboard()
        let local = validate()
        if !local.isEmpty {
            problems = local
            errorText = "راجع الحقول اللي عليها أحمر."
            Haptic.error()
            return
        }
        var body: [String: Any] = [:]
        if patientChanged {
            body["patient"] = patient.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        if rowsChanged {
            body["items"] = filledRows.map { $0.payload }
        }
        if body.isEmpty {
            dismiss()
            return
        }
        saving = true
        problems = []
        errorText = nil
        do {
            let update = try await api.updateInvoice(number, body: body)
            saving = false
            Haptic.success()
            onSaved(update.invoice)
            dismiss()
        } catch let apiError as ApiError {
            saving = false
            problems = apiError.fields
            if apiError.isUnauthorized {
                session.handleUnauthorized()
            }
            if apiError.code == "not_found" {
                errorText = "التعديل محتاج نسخة أحدث من البرنامج على الكمبيوتر (1.0.43 أو أحدث)."
            } else {
                errorText = apiError.message.isEmpty ? "مش قادر أحفظ التعديل" : apiError.message
            }
            Haptic.error()
        } catch {
            saving = false
            errorText = "مش قادر أحفظ التعديل. جرّب تاني."
            Haptic.error()
        }
    }
}
