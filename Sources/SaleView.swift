import SwiftUI

// MARK: - موديلات البيعة

struct SaleLine: Identifiable, Equatable {
    /// كود الصنف زي ما رجع من Fly — ده اللي بيتبعت في lines[].code
    var code = ""
    /// الباركود اللي اتمسح (للتفريق بين السطور لو الكود فاضي)
    var barcode = ""
    var name = ""
    var price: Double = 0
    var qty = 1
    /// pack = علبة (العبوات)، part = شريط (أجزاء)
    var unit = "pack"
    var stock: Double?

    var id: String { code.isEmpty ? barcode : code }
    var total: Double { price * Double(qty) }
}

struct SaleLookup {
    var code = ""
    var name = ""
    var price: Double = 0
    var barcode = ""
    var stock: Double?
    var foundBy = ""

    init(json: [String: Any] = [:]) {
        code = jStr(json["code"])
        name = jStr(json["name"])
        price = jDbl(json["price"])
        barcode = jStr(json["barcode"])
        foundBy = jStr(json["found_by"])
        if let number = json["stock"] as? NSNumber { stock = number.doubleValue }
    }
}

struct SaleAccount: Identifiable, Equatable {
    var id = ""
    var name = ""

    init(json: [String: Any] = [:]) {
        id = jStr(json["id"])
        name = jStr(json["name"])
    }
}

struct SaleConfig {
    var dryRun = false
    var missingSteps: [String] = []
    var steps: [String] = []
    var window = ""
    var typer = ""

    init(json: [String: Any] = [:]) {
        dryRun = jBool(json["dry_run"])
        missingSteps = jStrList(json["missing_steps"])
        steps = jStrList(json["steps"])
        window = jStr(json["window"])
        typer = jStr(json["typer"])
    }
}

struct SaleResult {
    var saleID = ""
    var message = ""
    var dryRun = false
    var typed = 0

    init(json: [String: Any] = [:]) {
        saleID = jStr(json["sale_id"])
        message = jStr(json["message"])
        dryRun = jBool(json["dry_run"])
        typed = jInt(json["typed"])
    }
}

// MARK: - النداءات

extension ApiClient {

    func barcodeItem(_ code: String) async throws -> SaleLookup {
        let data = try await call("/api/fly/barcode", query: ["code": code])
        return SaleLookup(json: jObj(data["item"]))
    }

    func saleAccounts() async throws -> [SaleAccount] {
        let data = try await call("/api/fly/sale/accounts")
        return jArr(data["items"]).map { SaleAccount(json: $0) }.filter { !$0.name.isEmpty }
    }

    func saleConfig() async throws -> SaleConfig {
        SaleConfig(json: try await call("/api/fly/sale/config"))
    }

    func submitSale(id: String, mode: String, account: String, note: String,
                    lines: [[String: Any]]) async throws -> SaleResult {
        let body: [String: Any] = [
            "id": id,
            "mode": mode,
            "account": account,
            "note": note,
            "lines": lines
        ]
        return SaleResult(json: try await call("/api/fly/sale", method: "POST", body: body))
    }
}

// MARK: - الشاشة

struct SaleView: View {
    @EnvironmentObject var session: Session

    @State private var lines: [SaleLine] = []
    @State private var account = ""
    @State private var note = ""
    @State private var accounts: [SaleAccount] = []
    @State private var config: SaleConfig?
    @State private var showScanner = false
    @State private var showAccounts = false
    @State private var manual = ""
    @State private var busy = false
    @State private var looking = false
    @State private var message: String?
    @State private var messageKind: Banner.Kind = .info
    /// بيتولّد مرة لكل سلة، فدوسة مرتين مش بتسجّل بيعتين
    @State private var saleID = UUID().uuidString

    var body: some View {
        ScrollView {
            VStack(spacing: 11) {
                if let message = message {
                    Banner(kind: messageKind, text: message)
                }
                if let config = config {
                    if config.dryRun {
                        Banner(kind: .warn, text: "تجربة: البيعة مش هتتكتب في Fly")
                    } else if !config.missingSteps.isEmpty {
                        Banner(kind: .warn, text: "مفاتيح شاشة المبيعات ناقصة على الكمبيوتر")
                    }
                }
                scanCard
                if !lines.isEmpty {
                    cartCard
                    accountCard
                    noteCard
                }
            }
            .padding(.horizontal, 14)
            .padding(.top, 8)
            .padding(.bottom, 20)
        }
        .background(Theme.bg.ignoresSafeArea())
        .navigationTitle("بيعة")
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom) {
            if !lines.isEmpty { sendBar }
        }
        .fullScreenCover(isPresented: $showScanner) {
            ScanScreen(onCode: handleScan,
                       onCancel: { showScanner = false },
                       types: [.ean13, .ean8, .upce, .code128, .code39, .code93, .itf14, .qr],
                       hint: "وجّه الكاميرا على باركود العلبة")
        }
        .sheet(isPresented: $showAccounts) {
            MenuSheet(title: "الحساب", items: accountItems) { picked in
                account = picked
            }
        }
        .task { await loadSetup() }
        .refreshable { await loadSetup() }
    }

    // MARK: - الأجزاء

    private var scanCard: some View {
        Card {
            VStack(spacing: 10) {
                Button {
                    Haptic.tap()
                    showScanner = true
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "barcode.viewfinder")
                            .font(.system(size: 17, weight: .bold))
                        Text(looking ? "بيدوّر..." : "امسح الباركود")
                    }
                }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(looking)

                HStack(spacing: 8) {
                    TextField("أو اكتب الباركود", text: $manual)
                        .font(.system(size: 15, weight: .semibold))
                        .keyboardType(.numberPad)
                        .autocorrectionDisabled(true)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 10)
                        .background(Theme.bg)
                        .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                    Button {
                        let code = manual.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !code.isEmpty else { return }
                        manual = ""
                        Task { await add(code) }
                    } label: {
                        Text("أضف")
                            .font(.system(size: 13.5, weight: .bold))
                            .foregroundColor(.white)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 11)
                            .background(Theme.accent)
                            .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var cartCard: some View {
        Card(padding: 12) {
            VStack(spacing: 9) {
                ForEach($lines) { $line in
                    HStack(spacing: 8) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(line.name.isEmpty ? line.code : line.name)
                                .font(.system(size: 13.5, weight: .bold))
                                .foregroundColor(Theme.ink)
                                .lineLimit(1)
                            HStack(spacing: 6) {
                                HStack(spacing: 0) {
                                    unitChip("علبة", on: line.unit == "pack") { line.unit = "pack" }
                                    unitChip("شريط", on: line.unit == "part") { line.unit = "part" }
                                }
                                .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                                Text("\(Format.money(line.price)) ج")
                                    .font(.system(size: 11.5, weight: .semibold))
                                    .foregroundColor(Theme.muted)
                            }
                        }
                        Spacer(minLength: 2)
                        HStack(spacing: 5) {
                            Button {
                                if line.qty > 1 { line.qty -= 1 }
                            } label: {
                                Image(systemName: "minus")
                                    .font(.system(size: 10, weight: .heavy))
                                    .foregroundColor(Theme.ink)
                                    .frame(width: 26, height: 26)
                                    .background(Theme.soft)
                                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                            }
                            .buttonStyle(.plain)
                            Text("\(line.qty)")
                                .font(.system(size: 14, weight: .heavy))
                                .foregroundColor(Theme.ink)
                                .frame(minWidth: 20)
                            Button {
                                if line.qty < 999 { line.qty += 1 }
                            } label: {
                                Image(systemName: "plus")
                                    .font(.system(size: 10, weight: .heavy))
                                    .foregroundColor(Theme.ink)
                                    .frame(width: 26, height: 26)
                                    .background(Theme.soft)
                                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                            }
                            .buttonStyle(.plain)
                        }
                        Text("\(Format.money(line.total)) ج")
                            .font(.system(size: 12.5, weight: .heavy))
                            .foregroundColor(Theme.accent)
                            .frame(minWidth: 58, alignment: .trailing)
                        Button {
                            lines.removeAll { $0.id == line.id }
                        } label: {
                            Image(systemName: "xmark")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundColor(Theme.muted)
                                .padding(5)
                        }
                        .buttonStyle(.plain)
                    }
                    if line.id != (lines.last?.id ?? "") {
                        Divider().overlay(Theme.line)
                    }
                }
            }
        }
    }

    private var accountCard: some View {
        Card(padding: 12) {
            Button {
                Haptic.tap()
                showAccounts = true
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "person.text.rectangle")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(Theme.accent)
                    Text(account.isEmpty ? "نقدي" : account)
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(Theme.ink)
                        .lineLimit(1)
                    Spacer(minLength: 4)
                    Image(systemName: "chevron.down")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(Theme.muted)
                }
            }
            .buttonStyle(.plain)
        }
    }

    private var noteCard: some View {
        Card(padding: 12) {
            TextField("ملاحظة", text: $note)
                .font(.system(size: 14, weight: .semibold))
                .autocorrectionDisabled(true)
                .onChange(of: note) { value in
                    if value.count > 200 { note = String(value.prefix(200)) }
                }
        }
    }

    private var sendBar: some View {
        VStack(spacing: 0) {
            Divider().overlay(Theme.line)
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 1) {
                    Text("\(lines.reduce(0) { $0 + $1.qty }) وحدة")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundColor(Theme.muted)
                    Text("\(Format.money(lines.reduce(0) { $0 + $1.total })) ج")
                        .font(.system(size: 15, weight: .heavy))
                        .foregroundColor(Theme.accent)
                }
                Spacer(minLength: 4)
                Button {
                    Task { await send() }
                } label: {
                    HStack(spacing: 6) {
                        if busy {
                            ProgressView()
                                .progressViewStyle(CircularProgressViewStyle(tint: .white))
                        } else {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.system(size: 14, weight: .bold))
                        }
                        Text(busy ? "بيبعت..." : "سجّل البيعة")
                    }
                }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(busy)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
        }
        .background(Theme.bg)
    }

    private func unitChip(_ title: String, on: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 10.5, weight: .heavy))
                .foregroundColor(on ? .white : Theme.muted)
                .padding(.horizontal, 7)
                .padding(.vertical, 3)
                .background(on ? Theme.accent : Theme.soft)
        }
        .buttonStyle(.plain)
    }

    private var accountItems: [MenuSheetItem] {
        var items: [MenuSheetItem] = [
            MenuSheetItem(id: "", title: "نقدي", icon: "banknote", isOn: account.isEmpty)
        ]
        for item in accounts {
            items.append(MenuSheetItem(id: item.name, title: item.name, isOn: item.name == account))
        }
        return items
    }

    // MARK: - الشغل

    private func loadSetup() async {
        guard let api = session.api else { return }
        if let fresh = try? await api.saleConfig() { config = fresh }
        if let list = try? await api.saleAccounts() { accounts = list }
    }

    private func handleScan(_ code: String) {
        showScanner = false
        Task { await add(code) }
    }

    private func add(_ raw: String) async {
        let scanned = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !scanned.isEmpty, !looking else { return }
        guard let api = session.api else { return }
        looking = true
        message = nil
        do {
            let item = try await api.barcodeItem(scanned)
            let itemCode = item.code.isEmpty ? scanned : item.code
            if let index = lines.firstIndex(where: { $0.code == itemCode }) {
                if lines[index].qty < 999 { lines[index].qty += 1 }
                Haptic.tap()
            } else {
                lines.append(SaleLine(code: itemCode, barcode: scanned, name: item.name,
                                      price: item.price, qty: 1, stock: item.stock))
                Haptic.success()
            }
        } catch {
            messageKind = .bad
            message = session.message(for: error)
            Haptic.error()
        }
        looking = false
    }

    private func send() async {
        guard let api = session.api, !busy, !lines.isEmpty else { return }
        busy = true
        message = nil
        do {
            let result = try await api.submitSale(
                id: saleID,
                mode: account.isEmpty ? "cash" : "credit",
                account: account,
                note: note.trimmingCharacters(in: .whitespacesAndNewlines),
                lines: lines.map { line -> [String: Any] in
                    ["code": line.code, "qty": line.qty, "unit": line.unit]
                })
            messageKind = result.dryRun ? .warn : .ok
            message = result.message.isEmpty ? "تم" : result.message
            lines = []
            note = ""
            account = ""
            saleID = UUID().uuidString
            Haptic.success()
        } catch {
            messageKind = .bad
            message = session.message(for: error)
            Haptic.error()
        }
        busy = false
    }
}
