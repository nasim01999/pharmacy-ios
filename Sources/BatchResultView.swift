import SwiftUI

/// نتيجة «حوّل واطبع» لمجموعة مذكرات: اللي اتطبع، واللي محتجز ومحتاج تعديل.
struct BatchResultView: View {
    @State private var outcome: BatchOutcome
    var onOpen: (Int) -> Void
    /// بتتنفّذ لو وافق يعمل الفواتير المكررة. بترجّع نتيجة التحويل الجديدة، أو nil لو فشلت.
    var onConfirmDuplicates: (([Int]) async -> BatchOutcome?)?

    @Environment(\.dismiss) private var dismiss
    @State private var confirming = false
    @State private var duplicateError: String?

    init(outcome: BatchOutcome,
         onOpen: @escaping (Int) -> Void,
         onConfirmDuplicates: (([Int]) async -> BatchOutcome?)? = nil) {
        _outcome = State(initialValue: outcome)
        self.onOpen = onOpen
        self.onConfirmDuplicates = onConfirmDuplicates
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    hero
                    if !outcome.heldRows.isEmpty { heldSection }
                    if !outcome.failedRows.isEmpty { failedSection }
                    if !outcome.duplicateRows.isEmpty { duplicatesSection }
                    if !outcome.message.isEmpty {
                        Banner(kind: .info, text: outcome.message)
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
            .navigationTitle("نتيجة التحويل")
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

    // MARK: - الأجزاء

    private var hero: some View {
        Card(padding: 18) {
            VStack(spacing: 9) {
                ZStack {
                    Circle()
                        .fill(outcome.printed > 0 ? Theme.goodBG : (outcome.held > 0 ? Theme.warnBG : Theme.badBG))
                        .frame(width: 62, height: 62)
                    Image(systemName: outcome.printed > 0 ? "printer.fill" : (outcome.held > 0 ? "lock.fill" : "exclamationmark"))
                        .font(.system(size: 25, weight: .heavy))
                        .foregroundColor(outcome.printed > 0 ? Theme.good : (outcome.held > 0 ? Theme.warn : Theme.bad))
                }
                Text(heroTitle)
                    .font(.system(size: 16, weight: .heavy))
                    .foregroundColor(Theme.ink)
                    .multilineTextAlignment(.center)
                Text(heroSubtitle)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(Theme.muted)
                    .multilineTextAlignment(.center)
                statsRow
            }
            .frame(maxWidth: .infinity)
        }
    }

    private var heroTitle: String {
        if outcome.printed > 0 { return "اتحوّلت واتطبعت" }
        if outcome.converted > 0 { return "اتحوّلت بس ماتطبعتش" }
        if !outcome.duplicateRows.isEmpty { return "فيه فواتير مكررة" }
        return "مفيش حاجة اتطبعت"
    }

    private var heroSubtitle: String {
        var bits: [String] = []
        if outcome.printed > 0 { bits.append("\(outcome.printed) فاتورة اتبعتت للطابعة") }
        if outcome.sheets > 0 { bits.append("\(outcome.sheets) ورقة") }
        if !outcome.requestedLabel.isEmpty { bits.append(outcome.requestedLabel) }
        if bits.isEmpty { return "راجع التفاصيل تحت." }
        return bits.joined(separator: " · ")
    }

    private var statsRow: some View {
        HStack(spacing: 6) {
            if outcome.printed > 0 { pill("اتطبع \(outcome.printed)", Theme.good) }
            if outcome.converted > 0 { pill("اتحوّل \(outcome.converted)", Theme.accent) }
            if outcome.held > 0 { pill("محتجز \(outcome.held)", Theme.warn) }
            if outcome.failed > 0 { pill("فشل \(outcome.failed)", Theme.bad) }
            if !outcome.duplicateRows.isEmpty { pill("مكرر \(outcome.duplicateRows.count)", Theme.warn) }
        }
    }

    private func pill(_ text: String, _ color: Color) -> some View {
        Text(text)
            .font(.system(size: 11, weight: .heavy))
            .foregroundColor(color)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(color.opacity(0.12))
            .clipShape(Capsule())
    }

    private var heldSection: some View {
        VStack(spacing: 9) {
            Card {
                VStack(alignment: .leading, spacing: 5) {
                    HStack(spacing: 6) {
                        Image(systemName: "lock.fill")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(Theme.warn)
                        Text("\(outcome.held) فاتورة محتجزة")
                            .font(.system(size: 14, weight: .heavy))
                            .foregroundColor(Theme.warn)
                        Spacer(minLength: 0)
                    }
                    Text("مش هتتطبع: فيها سطر «مبيعات غير مشفّرة».")
                        .font(.system(size: 12))
                        .foregroundColor(Theme.ink.opacity(0.85))
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            ForEach(outcome.heldRows) { row in
                Card(padding: 12) {
                    VStack(alignment: .leading, spacing: 7) {
                        HStack(spacing: 7) {
                            NumberBadge(text: "#\(row.number)")
                            Text(row.patient.isEmpty ? "بدون اسم" : row.patient)
                                .font(.system(size: 14, weight: .bold))
                                .foregroundColor(Theme.ink)
                                .lineLimit(1)
                            Spacer(minLength: 0)
                            Text("\(Format.money(row.total)) ج")
                                .font(.system(size: 13, weight: .heavy))
                                .foregroundColor(Theme.muted)
                        }
                        if !row.company.isEmpty {
                            Text(row.company)
                                .font(.system(size: 11.5, weight: .semibold))
                                .foregroundColor(Theme.muted)
                        }
                        ForEach(row.heldLines) { line in
                            HStack(alignment: .top, spacing: 6) {
                                Image(systemName: "circle.fill")
                                    .font(.system(size: 4))
                                    .foregroundColor(Theme.warn)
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
                            onOpen(row.number)
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: "square.and.pencil")
                                    .font(.system(size: 13, weight: .bold))
                                Text("افتح وعدّلها")
                            }
                        }
                        .buttonStyle(SoftButtonStyle())
                    }
                }
            }
        }
    }

    private var duplicatesSection: some View {
        VStack(spacing: 9) {
            Card {
                VStack(alignment: .leading, spacing: 5) {
                    HStack(spacing: 6) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(Theme.warn)
                        Text("\(outcome.duplicateRows.count) فاتورة مكررة")
                            .font(.system(size: 14, weight: .heavy))
                            .foregroundColor(Theme.warn)
                        Spacer(minLength: 0)
                    }
                    Text("ماعملتش عشان نفس الفاتورة اتعملت قبل كده. اختار لو تعملها تاني.")
                        .font(.system(size: 12))
                        .foregroundColor(Theme.ink.opacity(0.85))
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            ForEach(outcome.duplicateRows) { row in
                Card(padding: 12) {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(spacing: 7) {
                            NumberBadge(text: "#\(row.number)")
                            Text(row.patient.isEmpty ? "بدون اسم" : row.patient)
                                .font(.system(size: 14, weight: .bold))
                                .foregroundColor(Theme.ink)
                                .lineLimit(1)
                            Spacer(minLength: 0)
                            Text("\(Format.money(row.total)) ج")
                                .font(.system(size: 13, weight: .heavy))
                                .foregroundColor(Theme.muted)
                        }
                        if !row.company.isEmpty {
                            Text(row.company)
                                .font(.system(size: 11.5, weight: .semibold))
                                .foregroundColor(Theme.muted)
                        }
                        if !row.problemText.isEmpty {
                            Text(row.problemText)
                                .font(.system(size: 11.5))
                                .foregroundColor(Theme.muted)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
            }

            if let duplicateError = duplicateError {
                Banner(kind: .bad, text: duplicateError)
            }

            if onConfirmDuplicates != nil {
                Button {
                    Task { await confirmDuplicates() }
                } label: {
                    HStack(spacing: 6) {
                        if confirming {
                            ProgressView()
                                .progressViewStyle(CircularProgressViewStyle(tint: Theme.ink))
                        }
                        Text(confirming ? "بحوّل..." : "كمّل تحويل المكرر (\(outcome.duplicateRows.count))")
                    }
                }
                .buttonStyle(SoftButtonStyle())
                .disabled(confirming)
            }
        }
    }

    private func confirmDuplicates() async {
        guard let onConfirmDuplicates = onConfirmDuplicates, !confirming else { return }
        let ids = outcome.duplicateRows.map { $0.ticketID }
        guard !ids.isEmpty else { return }
        confirming = true
        duplicateError = nil
        let fresh = await onConfirmDuplicates(ids)
        confirming = false
        guard let fresh = fresh else {
            duplicateError = "مش قادر أكمل التحويل. جرّب تاني."
            return
        }
        merge(fresh)
        Haptic.success()
    }

    /// بنستبدل صفوف المكرر بالنتيجة الجديدة، وبنعيد حساب العدادات من الصفوف
    private func merge(_ fresh: BatchOutcome) {
        var rows = outcome.results
        for row in fresh.results {
            if let index = rows.firstIndex(where: { $0.ticketID == row.ticketID }) {
                rows[index] = row
            } else {
                rows.append(row)
            }
        }
        var merged = outcome
        merged.results = rows
        merged.printed = rows.filter { $0.status == "printed" }.count
        merged.converted = rows.filter { $0.status == "converted" }.count
        merged.held = rows.filter { $0.status == "held" }.count
        merged.failed = rows.filter { $0.status == "failed" }.count
        merged.sheets = outcome.sheets + fresh.sheets
        if !fresh.message.isEmpty { merged.message = fresh.message }
        outcome = merged
    }

    private var failedSection: some View {
        Card {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 6) {
                    Image(systemName: "xmark.octagon.fill")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(Theme.bad)
                    Text("\(outcome.failed) فاتورة ماحصلتش")
                        .font(.system(size: 13.5, weight: .heavy))
                        .foregroundColor(Theme.bad)
                    Spacer(minLength: 0)
                }
                ForEach(outcome.failedRows) { row in
                    VStack(alignment: .leading, spacing: 2) {
                        Text("مذكرة #\(row.ticketID)")
                            .font(.system(size: 12.5, weight: .bold))
                            .foregroundColor(Theme.ink)
                        if !row.patient.isEmpty {
                            Text(row.patient)
                                .font(.system(size: 11.5))
                                .foregroundColor(Theme.muted)
                        }
                        if !row.problemText.isEmpty {
                            Text(row.problemText)
                                .font(.system(size: 11.5, weight: .semibold))
                                .foregroundColor(Theme.bad)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(9)
                    .background(Theme.badBG)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
            }
        }
    }
}
