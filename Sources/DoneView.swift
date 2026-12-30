import SwiftUI

struct DoneView: View {
    let number: Int

    @EnvironmentObject var session: Session
    @EnvironmentObject var store: InvoicesStore
    @EnvironmentObject var router: Router

    @State private var share: ShareItem?
    @State private var note: String?
    @State private var noteKind: Banner.Kind = .info
    @State private var busy = false
    @State private var gate: ReviewGate?

    private var invoice: CreatedInvoice? { store.createdInvoice(number) }

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                hero
                if let note = note {
                    Banner(kind: noteKind, text: note)
                }
                actions
            }
            .padding(.horizontal, 14)
            .padding(.top, 16)
            .padding(.bottom, 24)
        }
        .background(Theme.bg.ignoresSafeArea())
        .navigationTitle("تمت الفاتورة")
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom) { bottomBar }
        .sheet(item: $share) { item in
            ShareSheet(items: [item.url])
        }
        .sheet(item: $gate) { gate in
            ReviewGateView(gate: gate) {
                Task { await printAgain(confirm: true) }
            }
        }
    }

    private var hero: some View {
        Card(padding: 20) {
            VStack(spacing: 10) {
                ZStack {
                    Circle()
                        .fill(Theme.goodBG)
                        .frame(width: 66, height: 66)
                    Image(systemName: "checkmark")
                        .font(.system(size: 28, weight: .heavy))
                        .foregroundColor(Theme.good)
                }
                Text(invoice?.duplicate == true ? "الفاتورة دي معمولة قبل كده" : "تم إنشاء الفاتورة")
                    .font(.system(size: 17, weight: .heavy))
                    .foregroundColor(Theme.ink)
                Text("رقم \(number)")
                    .font(.system(size: 26, weight: .heavy))
                    .foregroundColor(Theme.accent)
                if let invoice = invoice {
                    Text("الإجمالي \(Format.money(invoice.total)) ج · \(invoice.items) صنف")
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundColor(Theme.muted)
                }
                if let invoice = invoice, invoice.duplicate {
                    Banner(kind: .warn, text: "السيرفر رجّع نفس الفاتورة اللي اتعملت من دقيقتين، مش نسخة جديدة.")
                        .padding(.top, 4)
                }
                printStatus
            }
            .frame(maxWidth: .infinity)
        }
    }

    @ViewBuilder
    private var printStatus: some View {
        if let invoice = invoice {
            if invoice.printRequested {
                Banner(kind: invoice.printOK ? Banner.Kind.ok : Banner.Kind.bad,
                       text: invoice.printOK
                             ? (invoice.printMessage.isEmpty ? "اتبعتت للطابعة" : invoice.printMessage)
                             : "الطباعة: \(invoice.printMessage.isEmpty ? "فشلت" : invoice.printMessage)")
                    .padding(.top, 4)
            } else if invoice.skipped > 0 {
                Banner(kind: .warn, text: "\(invoice.skipped) سطر ماتحمّلش من فاتورة Fly")
                    .padding(.top, 4)
            } else {
                Banner(kind: .info, text: "الفاتورة اتحفظت في السجل، ولسه ماتطبعتش.")
                    .padding(.top, 4)
            }
        }
    }

    private var bottomBar: some View {
        VStack(spacing: 0) {
            Divider().overlay(Theme.line)
            Button {
                Haptic.tap()
                router.toList()
            } label: {
                Text("فاتورة تانية")
            }
            .buttonStyle(PrimaryButtonStyle())
            .padding(.horizontal, 14)
            .padding(.top, 10)
            .padding(.bottom, 6)
        }
        .background(Theme.bg)
    }

    private var actions: some View {
        VStack(spacing: 9) {
            HStack(spacing: 9) {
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
                .disabled(busy)

                Button {
                    Task { await printAgain() }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "printer")
                            .font(.system(size: 14, weight: .bold))
                        Text("اطبع تاني (\(PrintPrefs.label(PrintPrefs.size)))")
                    }
                }
                .buttonStyle(SoftButtonStyle())
                .disabled(busy)
            }

        }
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
        } catch {
            noteKind = .bad
            note = session.message(for: error)
        }
        busy = false
    }

    private func printAgain(confirm: Bool? = false) async {
        guard let api = session.api else { return }
        busy = true
        do {
            let message = try await api.printInvoice(number, size: PrintPrefs.size, confirm: confirm)
            noteKind = .ok
            note = message
            Haptic.success()
        } catch let err as ApiError where err.code == "review_confirm" {
            gate = ReviewGate(json: err.payload)
        } catch {
            noteKind = .bad
            note = session.message(for: error)
            Haptic.error()
        }
        busy = false
    }
}
