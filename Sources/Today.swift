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
    /// الاسم العربي اتكتب بتخمين من الكمبيوتر (1.0.48+)
    var nameGuess = false
    var printed = false
    var printedKnown = false
    var printedAt = ""
    var editedAt = ""
    var changedAfterPrint = false
    var held = false
    /// أسماء الأصناف اللي عملت الحجز (1.0.76+). فاضية لو الحجز مش بسبب صنف غير مكود
    var heldItems: [String] = []
    /// فاتورة ملغية على الكمبيوتر (1.0.76+): مالهاش طباعة
    var cancelled = false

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
        nameGuess = jBool(json["name_guess"])
        printed = jBool(json["printed"])
        printedAt = jStr(json["printed_at"])
        printedKnown = json["printed"] != nil || !printedAt.isEmpty
        editedAt = jStr(json["edited_at"])
        changedAfterPrint = jBool(json["changed_after_print"])
        held = jBool(json["held"])
        heldItems = jStrList(json["held_items"])
        cancelled = jBool(json["cancelled"])
    }

    /// محتجز بسبب صنف غير مكود. الحجز لأي سبب تاني بيطلع «محتجز» عادي
    var uncoded: Bool { held && !heldItems.isEmpty }

    /// «تم الطباعة · 18:22» أو «تم الطباعة» لو الوقت مش موجود
    var printedTag: String {
        let clock = Format.clock(printedAt)
        return clock.isEmpty ? "تم الطباعة" : "تم الطباعة · \(clock)"
    }

    var companyLine: String {
        if subCompany.isEmpty || subCompany == company { return company }
        if company.isEmpty { return subCompany }
        return "\(company) · \(subCompany)"
    }
}

struct TodayProblem: Identifiable {
    /// معرّف السطر من الكمبيوتر (1.1.34)، ولو مش موجود بنولّد واحد للعرض
    var serverID = ""
    var file = ""
    var company = ""
    var reason = ""
    var time = ""
    var date = ""
    var dismissed = false
    var dismissedAt = ""
    /// السيرفر بيقول نقدر نجرّب تاني، وبأي مسار (1.1.29+)
    var canRetry = false
    var retry = RetryTicket()

    init(json: [String: Any] = [:]) {
        serverID = jStr(json["id"])
        file = jStr(json["file"])
        company = jStr(json["company"])
        reason = jStr(json["reason"])
        time = jStr(json["time"])
        date = jStr(json["date"])
        dismissed = jBool(json["dismissed"])
        dismissedAt = jStr(json["dismissed_at"])
        canRetry = jBool(json["can_retry"])
        retry = RetryTicket(json: jObj(json["retry"]))
    }

    var id: String { serverID.isEmpty ? "\(file)|\(time)|\(reason)" : serverID }

    var canRetryNow: Bool { canRetry && retry.isValid }

    /// هوية الفشل: اسم الملف + وقت الفشل. فشل جديد في نفس الملف بياخد مفتاح جديد
    /// فاللي اتشال مابيمنعش الجديد إنه يظهر.
    var key: String {
        let stamp = time.isEmpty ? reason : time
        return "\(file)|\(stamp)"
    }
}

/// فشل قراءة اتشال من «اليوم» واتحفظ في أرشيف «فشل القراءة» عشان يتقرا بعدين
struct ArchivedFailure: Identifiable, Codable, Equatable {
    /// معرّف السطر على الكمبيوتر (بيتبعت في الشيل والرجوع)
    var serverID = ""
    var id = ""
    var file = ""
    var company = ""
    var reason = ""
    var time = ""
    var date = ""
    var path = ""
    var status = ""
    var dismissedAt = ""
    /// متى اتخزن على الجهاز (كاش للعرض من غير شبكة)
    var savedAt = Date()

    init(serverID: String = "", id: String = "", file: String = "", company: String = "",
         reason: String = "", time: String = "", date: String = "", path: String = "",
         status: String = "", dismissedAt: String = "") {
        self.serverID = serverID
        self.id = id.isEmpty ? (serverID.isEmpty ? UUID().uuidString : serverID) : id
        self.file = file
        self.company = company
        self.reason = reason
        self.time = time
        self.date = date
        self.path = path
        self.status = status
        self.dismissedAt = dismissedAt
    }

    init(json: [String: Any]) {
        let server = jStr(json["id"])
        serverID = server
        id = server.isEmpty ? UUID().uuidString : server
        file = jStr(json["file"])
        company = jStr(json["company"])
        reason = jStr(json["reason"])
        time = jStr(json["time"])
        date = jStr(json["date"])
        path = jStr(json["path"])
        status = jStr(json["status"])
        dismissedAt = jStr(json["dismissed_at"])
    }

    var savedAtText: String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "d/M HH:mm"
        return formatter.string(from: savedAt)
    }
}

struct TodayUnknown: Identifiable {
    var serverID = ""
    var file = ""
    var time = ""
    var company = ""
    var date = ""
    var dismissed = false
    var dismissedAt = ""

    init(json: [String: Any] = [:]) {
        serverID = jStr(json["id"])
        file = jStr(json["file"])
        time = jStr(json["time"])
        company = jStr(json["company"])
        date = jStr(json["date"])
        dismissed = jBool(json["dismissed"])
        dismissedAt = jStr(json["dismissed_at"])
    }

    var id: String { serverID.isEmpty ? "\(file)|\(time)" : serverID }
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
    /// هل السيرفر بعت حالة المراقبة؟ لو مابعتش، مانقولش «المراقبة متوقفة» غلط
    var hasWatch = false
    var printer = ""
    /// عدادات المشال من الكمبيوتر (1.1.34)
    var problemsDismissed = 0
    var unknownDismissed = 0

    init(json: [String: Any] = [:]) {
        date = jStr(json["date"])
        count = jInt(json["count"])
        autoCount = jInt(json["auto_count"])
        manualCount = jInt(json["manual_count"])
        total = jDbl(json["total"])
        companies = jArr(json["companies"]).map { TodayCompany(json: $0) }
            .filter { !$0.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        invoices = jArr(json["invoices"]).map { TodayInvoice(json: $0) }
        review = jArr(json["review"]).map { TodayReview(json: $0) }
        problems = jArr(json["problems"]).map { TodayProblem(json: $0) }
        problemsDismissed = jInt(json["problems_dismissed"])
        unknownDismissed = jInt(json["unknown_dismissed"])
        unknown = jArr(json["unknown"]).map { TodayUnknown(json: $0) }
        watch = WatchStatus(json: jObj(json["watch"]))
        hasWatch = json["watch"] != nil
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

    var printedCount: Int { invoices.filter { $0.printed }.count }

    var waitingCount: Int { invoices.filter { !$0.printed && !$0.held }.count }
}

// MARK: - يوم في قايمة الأيام

struct DaySummary: Identifiable, Equatable {
    var date = ""
    var count = 0
    var total: Double = 0
    var printed = 0
    var unprinted = 0
    /// الأرقام دي جاية من /api/days نفسها، مش محسوبة على الموبايل من السجل
    var authoritative = false

    var id: String { date }

    init(date: String = "", count: Int = 0, total: Double = 0,
         printed: Int = 0, unprinted: Int = 0, authoritative: Bool = false) {
        self.date = date
        self.count = count
        self.total = total
        self.printed = printed
        self.unprinted = unprinted
        self.authoritative = authoritative
    }

    init(json: [String: Any] = [:]) {
        date = jStr(json["date"])
        count = jInt(json["count"])
        total = jDbl(json["total"])
        printed = jInt(json["printed"])
        unprinted = jInt(json["unprinted"])
        authoritative = true
    }

    var label: String { Format.dayLabel(date) }

    /// «3 مستنية»: بنعرضها لما نبقى عارفين مين اتطبع فعلاً
    var waitingText: String {
        guard unprinted > 0, authoritative || printed > 0 else { return "" }
        return unprinted == 1 ? "واحدة مستنية" : "\(unprinted) مستنية"
    }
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
        return clock.isEmpty ? "تم الطباعة" : "تم الطباعة · \(clock)"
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
    /// المقاس اللي التطبيق طلبه، زي ما السيرفر رجّعه
    var requested = ""
    var paper = ""
    var sheets = 0
    var message = ""
    var held: [Int] = []

    init(json: [String: Any] = [:]) {
        numbers = jIntList(json["numbers"])
        held = jArr(json["held"]).map { jInt(jObj($0)["number"]) }.filter { $0 > 0 }
        printed = jInt(json["printed"])
        if json["printed"] == nil { printed = numbers.count }
        missing = jIntList(json["missing"])
        review = jIntList(json["review"])
        size = jStr(json["size"])
        requested = jStr(json["requested"])
        paper = jStr(json["paper"])
        sheets = jInt(json["sheets"])
        message = jStr(json["message"])
    }

    var sizeLabel: String { PrintPrefs.label(size) }
}

// MARK: - النداءات

extension ApiClient {

    /// الأيام اللي فيها فواتير (البرنامج على الكمبيوتر 1.0.42+)
    func days(limit: Int = 180) async throws -> [DaySummary] {
        let data = try await call("/api/days", query: ["limit": String(limit)])
        return jArr(data["days"]).map { DaySummary(json: $0) }
    }

    /// يوم التحويل. من غير day = النهاردة على الكمبيوتر، وبـ day = اليوم اللي المستخدم اختاره.
    func today(day: String = "", manual: Bool = true) async throws -> TodayData {
        var query: [String: String] = [:]
        if manual { query["manual"] = "1" }
        if !day.isEmpty { query["date"] = day }
        let data = try await call("/api/today", query: query)
        return TodayData(json: data)
    }

    func invoiceDetail(_ number: Int) async throws -> InvoiceDetail {
        InvoiceDetail(json: try await call("/api/invoice/\(number)"))
    }

    func printInvoices(_ numbers: [Int], size: String, confirm: Bool? = nil) async throws -> PrintResult {
        var body: [String: Any] = ["numbers": numbers, "size": size]
        if let confirm = confirm { body["confirm"] = confirm }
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
    @Published var size = PrintPrefs.size
    /// آخر تحديث ناجح، والرسالة لما التحديث يفشل والأرقام القديمة بتفضل معروضة
    @Published var lastGood: Date?
    @Published var stale: String?
    weak var session: Session?
    @Published var printing = false
    @Published var result: PrintResult?
    @Published var printError: String?
    /// بوابة «راجع قبل الطباعة» لما السيرفر يرد 409
    @Published var review: ReviewGate?
    /// حارس المراقبة من /api/watch/health
    @Published var watch: WatchHealth?
    private var watchLoadedAt: Date?
    private var archiveLoadedAt: Date?
    @Published var retrying = ""
    @Published var retryError: String?
    @Published var retryNote: String?
    @Published var archiveError: String?
    /// أرشيف «فشل القراءة»: اللي اتشال بالـ X بيتحفظ هنا بدل ما يتمسح
    @Published private(set) var archived: [ArchivedFailure] = []
    private static let archiveKey = "pharmacy_failure_archive"

    init() {
        loadArchive()
        loadSeen()
    }

    private func loadArchive() {
        guard let data = UserDefaults.standard.data(forKey: TodayStore.archiveKey),
              let list = try? JSONDecoder().decode([ArchivedFailure].self, from: data) else {
            archived = []
            return
        }
        archived = list
    }

    private func saveArchive() {
        if let data = try? JSONEncoder().encode(archived) {
            UserDefaults.standard.set(data, forKey: TodayStore.archiveKey)
        }
    }

    /// X على كارت الفشل: بيختفي من اليوم على طول، والشيل بيتبعت للكمبيوتر
    func archive(_ problem: TodayProblem, api: ApiClient?) async {
        let row = ArchivedFailure(serverID: problem.serverID,
                                  file: problem.file,
                                  company: problem.company,
                                  reason: problem.reason,
                                  time: problem.time,
                                  date: problem.date,
                                  path: problem.retry.path)
        archived.removeAll { $0.id == row.id }
        archived.insert(row, at: 0)
        if archived.count > 300 { archived = Array(archived.prefix(300)) }
        saveArchive()
        archiveError = nil
        guard let api = api else { return }
        do {
            _ = try await api.dismissFailure(id: problem.serverID, path: problem.retry.path, dismissed: true)
            await loadArchive(api: api)
        } catch let err as ApiError {
            // السطر اتحوّل أو اتمسح: القايمة بتتحدّث لوحدها
            if err.code == "dismiss_not_found" {
                await loadArchive(api: api)
            } else {
                archiveError = err.message.isEmpty ? "مش قادر أشيل السطر من الكمبيوتر." : err.message
            }
        } catch {
            archiveError = "مش قادر أشيل السطر من الكمبيوتر."
        }
    }

    /// X على سطر «ملفات مش معروفة»: بيختفي من اليوم وبيتحفظ في نفس الأرشيف
    func archiveUnknown(_ file: TodayUnknown, api: ApiClient?) async {
        let row = ArchivedFailure(serverID: file.serverID,
                                  file: file.file,
                                  company: file.company,
                                  reason: "ملف مش معروف",
                                  time: file.time,
                                  date: file.date)
        archived.removeAll { $0.id == row.id }
        archived.insert(row, at: 0)
        if archived.count > 300 { archived = Array(archived.prefix(300)) }
        saveArchive()
        archiveError = nil
        guard let api = api else { return }
        do {
            _ = try await api.dismissFailure(id: file.serverID, path: "", dismissed: true)
            await loadArchive(api: api)
        } catch let err as ApiError {
            if err.code == "dismiss_not_found" {
                await loadArchive(api: api)
            } else {
                archiveError = err.message.isEmpty ? "مش قادر أشيل السطر من الكمبيوتر." : err.message
            }
        } catch {
            archiveError = "مش قادر أشيل السطر من الكمبيوتر."
        }
    }

    /// رجّع فشل من الأرشيف لليوم
    func restore(_ failure: ArchivedFailure, api: ApiClient?) async {
        archived.removeAll { $0.id == failure.id }
        saveArchive()
        archiveError = nil
        guard let api = api, !failure.serverID.isEmpty || !failure.path.isEmpty else { return }
        do {
            _ = try await api.dismissFailure(id: failure.serverID, path: failure.path, dismissed: false)
        } catch let err as ApiError {
            archiveError = err.message.isEmpty ? "مش قادر أرجّع السطر." : err.message
        } catch {
            archiveError = "مش قادر أرجّع السطر."
        }
        await loadArchive(api: api)
    }

    /// قايمة المشالين من الكمبيوتر، وبتتحفظ ككاش للعرض من غير شبكة
    func loadArchive(api: ApiClient?) async {
        guard let api = api else { return }
        // بنعلّم إننا حاولنا، عشان سيرفر قديم مابيرجعش نطلب كل عشر ثواني
        archiveLoadedAt = Date()
        guard let list = try? await api.dismissedFailures() else { return }
        archived = list
        saveArchive()
    }

    /// معرّفات الفشل اللي ظهرت قبل كده، عشان الشريط يبان للسطور الجديدة بس
    @Published private(set) var seenFailures: Set<String> = []
    private static let seenKey = "pharmacy_seen_failures"

    private func loadSeen() {
        seenFailures = Set(UserDefaults.standard.stringArray(forKey: TodayStore.seenKey) ?? [])
    }

    private func saveSeen() {
        var list = Array(seenFailures)
        if list.count > 300 { list = Array(list.suffix(300)); seenFailures = Set(list) }
        UserDefaults.standard.set(list, forKey: TodayStore.seenKey)
    }

    /// الفشل الجديد اللي لسه ماشافهوش
    var newProblems: [TodayProblem] {
        visibleProblems.filter { !seenFailures.contains($0.id) }
    }

    var newUnknown: [TodayUnknown] {
        visibleUnknown.filter { !seenFailures.contains($0.id) }
    }

    var newFailureCount: Int { newProblems.count + newUnknown.count }

    /// سبب أول سطر جديد، زي ما السيرفر بيقوله
    var newFailureReason: String {
        if let problem = newProblems.first, !problem.reason.isEmpty { return problem.reason }
        if let problem = newProblems.first, !problem.file.isEmpty { return problem.file }
        if let file = newUnknown.first, !file.file.isEmpty { return file.file }
        return "ملفات محتاجة مراجعة"
    }

    /// اتفرّج على الشريط: بنعلّم السطور دي إنها اتشافت
    func markFailuresSeen() {
        for problem in newProblems { seenFailures.insert(problem.id) }
        for file in newUnknown { seenFailures.insert(file.id) }
        saveSeen()
    }

    /// كل اللي في شاشة «فشل القراءة»: السطور الفاشلة دلوقتي + المحفوظة
    var failureTotal: Int {
        visibleProblems.count + visibleUnknown.count + archived.count
    }

    /// عدد المشال: من عدادات الكمبيوتر، وإلا من القايمة المحفوظة
    var dismissedCount: Int {
        let total = (data?.problemsDismissed ?? 0) + (data?.unknownDismissed ?? 0)
        return max(total, archived.count)
    }

    /// رجّع فشل من الأرشيف لليوم تاني
    func restore(_ failure: ArchivedFailure) {
        archived.removeAll { $0.id == failure.id }
        saveArchive()
    }

    func clearArchive() {
        archived = []
        saveArchive()
    }

    private var archivedIDs: Set<String> {
        Set(archived.map { $0.id })
    }

    /// الملفات الفاشلة اللي لسه معروضة في اليوم (من غير المشال)
    var visibleProblems: [TodayProblem] {
        let ids = archivedIDs
        return (data?.problems ?? []).filter { !$0.dismissed && !ids.contains($0.id) }
    }

    var visibleUnknown: [TodayUnknown] {
        let ids = archivedIDs
        return (data?.unknown ?? []).filter { !$0.dismissed && !ids.contains($0.id) }
    }

    /// فاضي = النهاردة، وغير كده YYYY-MM-DD ليوم قديم اختاره من قايمة الأيام
    @Published var day = ""
    @Published var days: [DaySummary] = []

    var isToday: Bool { day.isEmpty }

    func setSize(_ newSize: String) {
        size = newSize
        PrintPrefs.size = newSize
    }

    var lastGoodText: String {
        guard let lastGood = lastGood else { return "" }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "HH:mm"
        return formatter.string(from: lastGood)
    }

    var dayLabel: String { day.isEmpty ? "النهاردة" : Format.dayLabel(day) }

    func load(api: ApiClient, quiet: Bool = false) async {
        if !quiet { state = .loading }
        do {
            let fresh = try await api.today(day: day)
            if !day.isEmpty && !fresh.date.isEmpty && fresh.date != day {
                // الكمبيوتر رجّع يوم تاني: نسخته قديمة وبتتجاهل تاريخ اليوم
                data = nil
                stale = nil
                state = .failed("البرنامج على الكمبيوتر مش بيرجّع الأيام القديمة. حدّثه.")
                return
            }
            data = fresh
            stale = nil
            lastGood = Date()
            state = .loaded
            // قايمة المشالين مرة واحدة في الجلسة، عشان مدخل «فشل القراءة»
            // يبان حتى لو الكمبيوتر مابيبعتش عدادات الشيل
            if archiveLoadedAt == nil { await loadArchive(api: api) }
            // حارس المراقبة بيتقرا مرة في الدقيقة، مش مع كل تحديث عشري
            if watch == nil || Date().timeIntervalSince(watchLoadedAt ?? .distantPast) > 60 {
                if let health = try? await api.watchHealth() {
                    watch = health
                    watchLoadedAt = Date()
                }
            }
            // المحدد بيتصفّى من اللي مش موجود خلاص
            let numbers = Set(fresh.invoices.map { $0.number })
            selected = selected.intersection(numbers)
            if day.isEmpty { rememberToday(fresh) }
        } catch {
            if Task.isCancelled { return }
            if let apiError = error as? ApiError, apiError.isUnauthorized {
                session?.handleUnauthorized()
            }
            let text = message(for: error)
            if data != nil {
                // الأرقام القديمة بتفضل زي ما هي، وبنقول آخر تحديث كان إمتى
                stale = text
            } else {
                state = .failed(text)
            }
        }
    }

    /// يبدّل اليوم ويعيد التحميل (فاضي = النهاردة)
    func open(day newDay: String, api: ApiClient) async {
        if day == newDay {
            // نفس اليوم بس القراية فشلت قبل كده: جرّب تاني
            if case .failed = state { await load(api: api) }
            return
        }
        day = newDay
        data = nil
        selected = []
        company = ""
        printError = nil
        state = .loading
        await load(api: api)
    }

    /// قايمة الأيام اللي فيها فواتير، الأحدث الأول.
    /// من /api/days، ولو النسخة على الكمبيوتر قديمة بنبنيها من السجل نفسه.
    func loadDays(api: ApiClient) async {
        if let list = try? await api.days(), !list.isEmpty {
            let clean = list.filter { !$0.date.isEmpty }
            if !clean.isEmpty {
                days = clean.sorted { $0.date > $1.date }
                return
            }
        }
        guard let items = try? await api.history(limit: 400) else { return }
        var order: [String] = []
        var rows: [String: DaySummary] = [:]
        for item in items {
            let key = TodayStore.dayKey(item)
            guard !key.isEmpty else { continue }
            if rows[key] == nil {
                rows[key] = DaySummary(date: key)
                order.append(key)
            }
            rows[key]?.count += 1
            rows[key]?.total += item.total
            if item.printed {
                rows[key]?.printed += 1
            } else {
                rows[key]?.unprinted += 1
            }
        }
        if let data = data, !data.date.isEmpty, rows[data.date] == nil {
            rows[data.date] = DaySummary(date: data.date, count: data.count, total: data.total)
            order.insert(data.date, at: 0)
        }
        days = order.compactMap { rows[$0] }.sorted { $0.date > $1.date }
    }

    /// تاريخ السجل: يا «YYYY-MM-DD» جاهز، يا أول ١٠ حروف من الوقت
    static func dayKey(_ item: HistoryItem) -> String {
        let date = item.date.trimmingCharacters(in: .whitespacesAndNewlines)
        if date.count == 10 && date.split(separator: "-").count == 3 { return date }
        let stamp = item.time.trimmingCharacters(in: .whitespacesAndNewlines)
        return stamp.count >= 10 ? String(stamp.prefix(10)) : ""
    }

    private func rememberToday(_ data: TodayData) {
        guard !data.date.isEmpty else { return }
        if let index = days.firstIndex(where: { $0.date == data.date }) {
            days[index].count = data.count
            days[index].total = data.total
            days[index].printed = data.printedCount
            days[index].unprinted = data.waitingCount
        } else {
            days.insert(DaySummary(date: data.date, count: data.count, total: data.total,
                                   printed: data.printedCount, unprinted: data.waitingCount), at: 0)
        }
    }

    /// رسالة مفهومة: المسار مش موجود يعني البرنامج على الكمبيوتر قديم
    func message(for error: Error) -> String {
        let generic = day.isEmpty ? "مش قادر أجيب فواتير النهاردة" : "مش قادر أجيب فواتير اليوم ده"
        guard let apiError = error as? ApiError else { return generic }
        if apiError.code == "not_found" || (apiError.status == 404 && apiError.code.isEmpty) {
            return "شاشة اليوم محتاجة نسخة 1.0.43 أو أحدث من البرنامج على الكمبيوتر."
        }
        return apiError.message.isEmpty ? generic : apiError.message
    }

    var visibleInvoices: [TodayInvoice] {
        guard let data = data else { return [] }
        if company.isEmpty { return data.invoices }
        return data.invoices.filter { $0.company == company }
    }

    /// اللي بيتحدد بالجملة: لسه ماتطبعش، مش محتجز، ومش ملغي.
    /// المتطبع مابيتحددش معاهم، وبيتحدد بإيده لو حب يطبعه تاني.
    var bulkSelectable: [TodayInvoice] {
        // printedKnown: لو الكمبيوتر قديم ومابيبعتش حالة الطباعة، مانحددهاش بالجملة
        visibleInvoices.filter { !$0.printed && !$0.held && !$0.cancelled && $0.printedKnown }
    }

    var bulkSelectableCount: Int { bulkSelectable.count }

    var allVisibleSelected: Bool {
        let list = bulkSelectable
        return !list.isEmpty && list.allSatisfy { selected.contains($0.number) }
    }

    var heldCount: Int {
        visibleInvoices.filter { $0.held }.count
    }

    /// بيحدد اللي لسه ماتطبعش بس (المتطبع والمحتجز والملغي مش معاهم)
    func selectUnprinted() {
        for invoice in bulkSelectable {
            selected.insert(invoice.number)
        }
    }

    var selectedTotal: Double {
        visibleInvoices.filter { selected.contains($0.number) }.reduce(0) { $0 + $1.total }
    }

    var selectedCount: Int {
        visibleInvoices.filter { selected.contains($0.number) }.count
    }

    /// المحدد اللي كان متطبع قبل كده، يعني اتحدد بإيده عشان يطبع تاني
    var selectedPrintedCount: Int {
        visibleInvoices.filter { selected.contains($0.number) && $0.printed }.count
    }

    func toggle(_ number: Int) {
        if let invoice = visibleInvoices.first(where: { $0.number == number }), invoice.held || invoice.cancelled {
            return
        }
        if selected.contains(number) { selected.remove(number) } else { selected.insert(number) }
    }

    /// on: بيحدد اللي لسه ماتطبعش بس. off: بيصفّي المحدد كله في اللي معروض.
    func setAllVisible(_ on: Bool) {
        if on {
            for invoice in bulkSelectable { selected.insert(invoice.number) }
        } else {
            for invoice in visibleInvoices { selected.remove(invoice.number) }
        }
    }

    func numbersToPrint() -> [Int] {
        let picked = visibleInvoices.filter { selected.contains($0.number) }.map { $0.number }
        return picked.sorted()
    }

    /// إعادة محاولة ملف فشل: مسار لـ auto أو أكواد لـ fly
    func retry(_ problem: TodayProblem, api: ApiClient?) async {
        guard problem.canRetryNow, retrying.isEmpty, let api = api else { return }
        retrying = problem.file
        retryError = nil
        retryNote = nil
        do {
            let outcome = try await api.retryFile(problem.retry)
            retryNote = outcome.note
            await load(api: api, quiet: true)
        } catch let err as ApiError {
            if err.isUnauthorized { session?.handleUnauthorized() }
            retryError = err.message.isEmpty ? "مش قادر أجرّب الملف ده تاني." : err.message
        } catch {
            retryError = "مش قادر أجرّب الملف ده تاني."
        }
        retrying = ""
    }

    func printSelected(api: ApiClient, confirm: Bool? = false) async {
        let numbers = numbersToPrint()
        guard !numbers.isEmpty, !printing else { return }
        printing = true
        printError = nil
        review = nil
        var didPrint = false
        do {
            let outcome = try await api.printInvoices(numbers, size: size, confirm: confirm)
            result = outcome
            didPrint = outcome.printed > 0
        } catch let apiError as ApiError {
            if apiError.code == "review_confirm" {
                // بوابة المراجعة: بنعرض الأسباب وهو يقرر
                review = ReviewGate(json: apiError.payload)
            } else if apiError.code == "invoice_held" {
                let partial = PrintResult(json: apiError.payload)
                if partial.printed > 0 || !partial.numbers.isEmpty {
                    result = partial
                    didPrint = partial.printed > 0
                } else {
                    let held = partial.held
                    printError = held.isEmpty
                        ? "فيه فواتير محتجزة مش هتتطبع. افتحها وعدّل السطر المشفّر الأول."
                        : "مش هتتطبع، محتجزة: " + held.map { "#\($0)" }.joined(separator: " · ")
                }
            } else if apiError.isUnauthorized {
                session?.handleUnauthorized()
            } else if apiError.status == 0 {
                // الطلب وقف قبل ما نعرف النتيجة: الورق ممكن يكون طلع فعلاً
                printError = "الطباعة وقفت قبل ما نعرف النتيجة. بص على الطابعة قبل ما تعيد."
            } else {
                printError = apiError.message.isEmpty ? "الطباعة فشلت" : apiError.message
            }
        } catch {
            printError = "الطباعة فشلت. جرّب تاني."
        }
        // بعد أي محاولة بنقرا من الكمبيوتر تاني، عشان اللي اتطبع فعلاً يبان مطبوع
        await load(api: api, quiet: true)
        if didPrint { selected = [] }
        printing = false
    }
}
