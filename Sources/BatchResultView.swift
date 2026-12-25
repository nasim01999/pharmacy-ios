import SwiftUI

/// نتيجة «حوّل واطبع» لمجموعة مذكرات: اللي اتطبع، واللي محتجز ومحتاج تعديل.
struct BatchResultView: View {
    let outcome: BatchOutcome
    var onOpen: (Int) -> Void

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    hero
                    if !outcome.heldRows.isEmpty { heldSection }
                    if !outcome.failedRows.isEmpty { failedSection }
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
        return "مفيش حاجة اتطبعت"
    }

    private var heroSubtitle: String {
        var bits: [String] = []
        if outcome.printed > 0 { bits.append("\(outcome.printed) فاتورة اتبعتت للطابعة") }
        if outcome.sheets > 0 { bits.append("\(outcome.sheets) ورقة") }
        if !outcome.sizeLabel.isEmpty { bits.append(outcome.sizeLabel) }
        if bits.isEmpty { return "راجع التفاصيل تحت." }
        return bits.joined(separator: " · ")
    }

    private var statsRow: some View {
        HStack(spacing: 6) {
            if outcome.printed > 0 { pill("اتطبع \(outcome.printed)", Theme.good) }
            if outcome.converted > 0 { pill("اتحوّل \(outcome.converted)", Theme.accent) }
            if outcome.held > 0 { pill("محتجز \(outcome.held)", Theme.warn) }
            if outcome.failed > 0 { pill("فشل \(outcome.failed)", Theme.bad) }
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
                    Text("الفاتورة دي اتعملت على الكمبيوتر بس مش هتتطبع، لأن فيها سطر «مبيعات غير مشفّرة». افتحها، بدّل السطر بإيدك، وبعدين اطبعها.")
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
                        .buttonStyle(SoftButtonStyle(height: 42))
                    }
                }
            }
        }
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
