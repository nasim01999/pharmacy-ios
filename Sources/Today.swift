import Foundation
import SwiftUI

// MARK: - قراية قوايم وحقول اختيارية

func jStrList(_ v: Any?) -> [String] {
    if let list = v as? [String] { return list.filter { !$0.isEmpty } }
    if let list = v as? [Any] { return list.map { jStr($0) }.filter { !$0.isEmpty } }
    if let one = v as? String, !one.isEmpty { return [one] }
    return []
}

func jIntList(_ v: Any?) -> [Int] {
    if let list = v as? [NSNumber] { return list.map { $0.intValue } }
    if let list = v as? [Any] { return list.map { jInt($0) } }
    if let one = v as? NSNumber { return [one.intValue] }
    if let one = v as? String, let n = Int(one) { return [n] }
    return []
}

/// حقل «راجع» ممكن ييجي نص، أو {field, kind}
func jFieldNames(_ v: Any?) -> [String] {
    guard let list = v as? [Any] else { return jStrList(v) }
    var out: [String] = []
    for item in list {
        if let text = item as? String {
            if !text.isEmpty { out.append(text) }
        } else {
            let name = jStr(jObj(item)["field"])
            if !name.isEmpty { out.append(name) }
        }
    }
    return out
}

// MARK: - حالة المراقبة

struct WatchStatus {
    var on = false
    var folder = ""
    var lastScan = ""
    var mode = ""
    var phone = false

    init(json: [String: Any] = [:]) {
        on = jBool(json["on"])
        folder = jStr(json["folder"])
        lastScan = jStr(json["last_scan"])
        mode = jStr(json["mode"])
        phone = jBool(json["phone"])
    }

    /// الوضع الصامت = الملفات بتتحوّل لوحدها من غير نافذة على الكمبيوتر
    var isSilent: Bool { mode.lowercased() == "silent" }
}

// MARK: - يوم التحويل

struct TodayCompany: Identifiable {
    var name = ""
    var count = 0
    var total: Double = 0
    var patients: [String] = []

    var id: String { name }

    init(json: [String: Any] = [:]) {
        name = jStr(json["name"])
        count = jInt(json["count"])
        total = jDbl(json["total"])
        patients = jStrList(json["patients"])
    }
}

struct TodayInvoice: Identifiable {
    var number = 0
    var company = ""
    var companyKey = ""
    var subCompany = ""
    var patient = ""
    var total: Double = 0
    var time = ""
    var approvalNo = ""
    var cardNo = ""
    var items = 0
    var invoiceDate = ""
    var auto = false
    var review: [String] = []
    var printed = false
    var printedAt = ""
    var editedAt = ""
    var changedAfterPrint = false
    var held = false

    var id: Int { number }

    init(json: [String: Any] = [:]) {
        number = jInt(json["number"])
        company = jStr(json["company"])
        companyKey = jStr(json["company_key"])
        subCompany = jStr(json["sub_company"])
        patient = jStr(json["patient"])
        total = jDbl(json["total"])
        time = jStr(json["time"])
        approvalNo = jStr(json["approval_no"])
        cardNo = jStr(json["card_no"])
        items = jInt(json["items"])
        invoiceDate = jStr(json["invoice_date"])
        auto = jBool(json["auto"])
        review = jFieldNames(json["review"])
        printed = jBool(json["printed"])
        printedAt = jStr(json["printed_at"])
        editedAt = jStr(json["edited_at"])
        changedAfterPrint = jBool(json["changed_after_print"])
        held = jBool(json["held"])
    }

    /// «اتطبع 18:22» أو «اتطبع» لو الوقت مش موجود
    var printedTag: String {
        let clock = Format.clock(printedAt)
        return clock.isEmpty ? "اتطبع" : "اتطبع \(clock)"
    }

    var companyLine: String {
        if subCompany.isEmpty || subCompany == company { return company }
        if company.isEmpty { return subCompany }
        return "\(company) · \(subCompany)"
    }
}

struct TodayProblem: Identifiable {
    let id = UUID()
    var file = ""
    var company = ""
    var reason = ""
    var time = ""

    init(json: [String: Any] = [:]) {
        file = jStr(json["file"])
        company = jStr(json["company"])
        reason = jStr(json["reason"])
        time = jStr(json["time"])
    }
}

struct TodayUnknown: Identifiable {
    let id = UUID()
    var file = ""
    var time = ""

    init(json: [String: Any] = [:]) {
        file = jStr(json["file"])
        time = jStr(json["time"])
    }
}

struct TodayReview: Identifiable {
    var number = 0
    var patient = ""
    var company = ""
    var fields: [String] = []

    var id: Int { number }

    init(json: [String: Any] = [:]) {
        number = jInt(json["number"])
        patient = jStr(json["patient"])
        company = jStr(json["company"])
        fields = jFieldNames(json["fields"])
    }
}

struct TodayData {
    var date = ""
    var count = 0
    var autoCount = 0
    var manualCount = 0
    var total: Double = 0
    var companies: [TodayCompany] = []
    var invoices: [TodayInvoice] = []
    var review: [TodayReview] = []
    var problems: [TodayProblem] = []
    var unknown: [TodayUnknown] = []
    var watch = WatchStatus()
    var printer = ""

    init(json: [String: Any] = [:]) {
        date = jStr(json["date"])
        count = jInt(json["count"])
        autoCount = jInt(json["auto_count"])
        manualCount = jInt(json["manual_count"])
        total = jDbl(json["total"])
        companies = jArr(json["companies"]).map { TodayCompany(json: $0) }
        invoices = jArr(json["invoices"]).map { TodayInvoice(json: $0) }
        review = jArr(json["review"]).map { TodayReview(json: $0) }
        problems = jArr(json["problems"]).map { TodayProblem(json: $0) }
        unknown = jArr(json["unknown"]).map { TodayUnknown(json: $0) }
        watch = WatchStatus(json: jObj(json["watch"]))
        printer = TodayData.printerName(json["printer"])
        if count == 0 && !invoices.isEmpty { count = invoices.count }
        if review.isEmpty {
            review = invoices.filter { !$0.review.isEmpty }.map { invoice in
                let json: [String: Any] = ["number": invoice.number, "patient": invoice.patient,
                                           "company": invoice.company, "fields": invoice.review]
                return TodayReview(json: json)
            }
        }
    }

    /// الطابعة ممكن تيجي نص أو {name: ...}
    static func printerName(_ value: Any?) -> String {
        if let text = value as? String { return text }
        let dict = jObj(value)
        if dict.isEmpty { return "" }
        let name = jStr(dict["name"])
        return name.isEmpty ? jStr(dict["printer"]) : name
    }

    var reviewCount: Int { review.count }

    var heldCount: Int { invoices.filter { $0.held }.count }
}

// MARK: - تعديل الفاتورة

struct EditProblem: Identifiable {
    let id = UUID()
    var row = 0            // 1-based، و0 = مشكلة في الفاتورة كلها
    var field = ""         // name | qty | price | total | patient | items
    var message = ""

    init(json: [String: Any] = [:]) {
        row = jInt(json["row"])
        field = jStr(json["field"])
        message = jStr(json["message"])
    }

    var fieldLabel: String {
        switch field.lowercased() {
        case "name": return "اسم الصنف"
        case "qty": return "الكمية"
        case "price": return "السعر"
        case "total": return "الإجمالي"
        case "patient": return "اسم المريض"
        case "items": return "الأصناف"
        default: return field
        }
    }

    /// نص جاهز للعرض: مع رقم السطر لو المشكلة في سطر
    var displayText: String {
        if row > 0 {
            return message.isEmpty ? "سطر \(row): \(fieldLabel)" : "سطر \(row): \(message)"
        }
        return message.isEmpty ? fieldLabel : message
    }
}

struct InvoiceUpdate {
    var invoice: InvoiceDetail
    var changed: [String] = []
    var editedAt = ""
    var changedAfterPrint = false

    init(json: [String: Any] = [:]) {
        invoice = InvoiceDetail(json: json)
        changed = jStrList(json["changed"])
        editedAt = jStr(json["edited_at"])
        changedAfterPrint = jBool(json["changed_after_print"])
    }
}

// MARK: - فاتورة واحدة

struct InvoiceItem: Identifiable {
    let id = UUID()
    var name = ""
    var qty = ""
    var type = ""
    var price: Double = 0
    var total: Double = 0

    init(json: [String: Any] = [:]) {
        name = jStr(json["name"])
        qty = jStr(json["qty"])
        type = jStr(json["type"])
        price = jDbl(json["price"])
        total = jDbl(json["total"])
    }
}

struct ReviewField: Identifiable {
    let id = UUID()
    var field = ""
    var kind = ""

    init(json: [String: Any] = [:]) {
        field = jStr(json["field"])
        kind = jStr(json["kind"])
    }

    /// اسم الحقل بالعربي لو معروف، وإلا زي ما هو
    var label: String {
        switch field.lowercased() {
        case "patient", "patient_name": return "اسم المريض"
        case "total": return "الإجمالي"
        case "company": return "الشركة"
        case "sub_company": return "الجهة"
        case "approval_no": return "رقم الموافقة"
        case "card_no": return "رقم الكارت"
        case "items": return "الأصناف"
        case "date", "invoice_date": return "التاريخ"
        case "qty": return "الكمية"
        case "price": return "السعر"
        case "name": return "اسم الصنف"
        case "type": return "النوع"
        default: return field
        }
    }
}

struct InvoiceDetail {
    var number = 0
    var patient = ""
    var company = ""
    var subCompany = ""
    var total: Double = 0
    var time = ""
    var date = ""
    var approvalNo = ""
    var cardNo = ""
    var auto = false
    var exists = true
    var printed = false
    var printedAt = ""
    var editedAt = ""
    var changedAfterPrint = false
    var held = false
    var heldLines: [HeldLine] = []
    var edits: [String] = []
    var itemsCount = 0
    var review: [ReviewField] = []
    var items: [InvoiceItem] = []
    var pdfURL = ""

    init(json: [String: Any] = [:]) {
        // الحقول ممكن تكون جوه invoice أو جنبه
        var source = jObj(json["invoice"])
        if source.isEmpty { source = json }
        func value(_ key: String) -> Any? {
            if let v = source[key] { return v }
            return json[key]
        }
        number = jInt(value("number"))
        patient = jStr(value("patient"))
        company = jStr(value("company"))
        subCompany = jStr(value("sub_company"))
        total = jDbl(value("total"))
        time = jStr(value("time"))
        date = jStr(value("invoice_date"))
        if date.isEmpty { date = jStr(value("date")) }
        approvalNo = jStr(value("approval_no"))
        cardNo = jStr(value("card_no"))
        auto = jBool(value("auto"))
        printed = jBool(value("printed"))
        printedAt = jStr(value("printed_at"))
        editedAt = jStr(value("edited_at"))
        changedAfterPrint = jBool(value("changed_after_print"))
        held = jBool(value("held"))
        heldLines = jArr(value("held_lines")).map { HeldLine(json: $0) }
        edits = jStrList(value("edits"))
        itemsCount = jInt(value("items_count"))
        if let flag = value("exists") as? NSNumber { exists = flag.boolValue }
        if let flag = value("exists") as? Bool { exists = flag }
        pdfURL = jStr(value("pdf_url"))
        items = jArr(value("items")).map { InvoiceItem(json: $0) }
        review = jArr(value("review")).map { ReviewField(json: $0) }
    }

    var printedTag: String {
        let clock = Format.clock(printedAt)
        return clock.isEmpty ? "اتطبع" : "اتطبع \(clock)"
    }

    var isEdited: Bool { !editedAt.isEmpty }
}

// MARK: - نتيجة الطباعة

struct PrintResult: Identifiable {
    let id = UUID()
    var printed = 0
    var numbers: [Int] = []
    var missing: [Int] = []
    var review: [Int] = []
    var size = ""
    var sheets = 0
    var message = ""
    var held: [Int] = []

    init(json: [String: Any] = [:]) {
        numbers = jIntList(json["numbers"])
        held = jArr(json["held"]).map { jInt(jObj($0)["number"]) }.filter { $0 > 0 }
        printed = jInt(json["printed"])
        if printed == 0 { printed = numbers.count }
        missing = jIntList(json["missing"])
        review = jIntList(json["review"])
        size = jStr(json["size"])
        sheets = jInt(json["sheets"])
        message = jStr(json["message"])
    }

    var sizeLabel: String {
        switch size {
        case "A4": return "A4"
        case "A5": return "A5"
        case "A5_ON_A4": return "A5 على A4"
        case "": return ""
        default: return size
        }
    }
}

// MARK: - النداءات

extension ApiClient {

    /// يوم التحويل. من غير date = النهاردة على الكمبيوتر.
    func today(manual: Bool = true) async throws -> TodayData {
        var query: [String: String] = [:]
        if manual { query["manual"] = "1" }
        let data = try await call("/api/today", query: query)
        return TodayData(json: data)
    }

    func invoiceDetail(_ number: Int) async throws -> InvoiceDetail {
        InvoiceDetail(json: try await call("/api/invoice/\(number)"))
    }

    func printInvoices(_ numbers: [Int], size: String) async throws -> PrintResult {
        let body: [String: Any] = ["numbers": numbers, "size": size]
        let data = try await call("/api/invoices/print", method: "POST", body: body)
        return PrintResult(json: data)
    }

    /// تعديل فاتورة: بيتبعت اللي اتغيّر بس (patient / client / items)
    func updateInvoice(_ number: Int, body: [String: Any]) async throws -> InvoiceUpdate {
        InvoiceUpdate(json: try await call("/api/invoice/\(number)", method: "PUT", body: body))
    }

    func autoStatus() async throws -> WatchStatus {
        WatchStatus(json: try await call("/api/auto/status"))
    }
}

// MARK: - حالة شاشة اليوم

final class TodayStore: ObservableObject {

    enum LoadState: Equatable {
        case idle
        case loading
        case loaded
        case failed(String)
    }

    @Published var data: TodayData?
    @Published var state: LoadState = .idle
    @Published var selected: Set<Int> = []
    @Published var company = ""
    @Published var size = "A5_ON_A4"
    @Published var printing = false
    @Published var result: PrintResult?
    @Published var printError: String?

    func load(api: ApiClient, quiet: Bool = false) async {
        if !quiet { state = .loading }
        do {
            let fresh = try await api.today()
            data = fresh
            state = .loaded
            // المحدد بيتصفّى من اللي مش موجود خلاص
            let numbers = Set(fresh.invoices.map { $0.number })
            selected = selected.intersection(numbers)
        } catch {
            if Task.isCancelled { return }
            state = .failed(message(for: error))
        }
    }

    /// رسالة مفهومة: المسار مش موجود يعني البرنامج على الكمبيوتر قديم
    func message(for error: Error) -> String {
        guard let apiError = error as? ApiError else { return "مش قادر أجيب فواتير النهاردة" }
        if apiError.code == "not_found" || (apiError.status == 404 && apiError.code.isEmpty) {
            return "شاشة اليوم محتاجة نسخة أحدث من البرنامج على الكمبيوتر (1.0.39 أو أحدث). حدّث البرنامج، وبعدين اعمل تحديث هنا."
        }
        return apiError.message.isEmpty ? "مش قادر أجيب فواتير النهاردة" : apiError.message
    }

    var visibleInvoices: [TodayInvoice] {
        guard let data = data else { return [] }
        if company.isEmpty { return data.invoices }
        return data.invoices.filter { $0.company == company }
    }

    var allVisibleSelected: Bool {
        let visible = visibleInvoices
        return !visible.isEmpty && visible.allSatisfy { selected.contains($0.number) }
    }

    /// اللي محتاج طباعة: ماتطبعش، أو اتطبع وبعدين اتعدّل (الورقة بقت قديمة).
    /// المحتجز مستثنى، لأنه مش هيتطبع غير لما يتعدّل.
    var unprintedVisible: [TodayInvoice] {
        visibleInvoices.filter { !$0.held && (!$0.printed || $0.changedAfterPrint) }
    }

    var heldCount: Int {
        visibleInvoices.filter { $0.held }.count
    }

    var unprintedVisibleCount: Int { unprintedVisible.count }

    var allVisiblePrinted: Bool {
        !visibleInvoices.isEmpty && unprintedVisibleCount == 0
    }

    /// بيحدد اللي لسه ماتطبعش بس
    func selectUnprinted() {
        for invoice in unprintedVisible {
            selected.insert(invoice.number)
        }
    }

    var selectedTotal: Double {
        visibleInvoices.filter { selected.contains($0.number) }.reduce(0) { $0 + $1.total }
    }

    var selectedCount: Int {
        visibleInvoices.filter { selected.contains($0.number) }.count
    }

    func toggle(_ number: Int) {
        if let invoice = visibleInvoices.first(where: { $0.number == number }), invoice.held { return }
        if selected.contains(number) { selected.remove(number) } else { selected.insert(number) }
    }

    func setAllVisible(_ on: Bool) {
        for invoice in visibleInvoices where !invoice.held {
            if on { selected.insert(invoice.number) } else { selected.remove(invoice.number) }
        }
    }

    func numbersToPrint() -> [Int] {
        let picked = visibleInvoices.filter { selected.contains($0.number) }.map { $0.number }
        return picked.sorted()
    }

    func printSelected(api: ApiClient) async {
        let numbers = numbersToPrint()
        guard !numbers.isEmpty, !printing else { return }
        printing = true
        printError = nil
        do {
            let outcome = try await api.printInvoices(numbers, size: size)
            result = outcome
            await load(api: api, quiet: true)
        } catch let apiError as ApiError {
            if apiError.code == "invoice_held" {
                let partial = PrintResult(json: apiError.payload)
                if partial.printed > 0 || !partial.numbers.isEmpty {
                    result = partial
                } else {
                    let numbers = partial.held
                    printError = numbers.isEmpty
                        ? "فيه فواتير محتجزة مش هتتطبع. افتحها وعدّل السطر المشفّر الأول."
                        : "مش هتتطبع، محتجزة: " + numbers.map { "#\($0)" }.joined(separator: " · ")
                }
            } else {
                printError = apiError.message.isEmpty ? "الطباعة فشلت" : apiError.message
            }
        } catch {
            printError = "الطباعة فشلت. جرّب تاني."
        }
        printing = false
    }
}
