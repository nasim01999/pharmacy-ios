import Foundation

// MARK: - قراية الردود (السيرفر بيرجّع JSON بأرقام ونصوص مختلطة)

func jObj(_ v: Any?) -> [String: Any] { (v as? [String: Any]) ?? [:] }
func jArr(_ v: Any?) -> [[String: Any]] { (v as? [[String: Any]]) ?? [] }

func jStr(_ v: Any?) -> String {
    if let s = v as? String { return s }
    if let n = v as? NSNumber { return n.stringValue }
    return ""
}

func jInt(_ v: Any?) -> Int {
    if let n = v as? NSNumber { return n.intValue }
    if let s = v as? String { return Int(Format.number(s)) }
    return 0
}

func jDbl(_ v: Any?) -> Double {
    if let n = v as? NSNumber { return n.doubleValue }
    if let s = v as? String { return Format.number(s) }
    return 0
}

/// علامة «الفاتورة فيها صنف غير مشفّر». الكمبيوتر لسه بيضيفها للرد،
/// فالاسم مش مثبّت في العقد: بنقرا الأشكال المحتملة، ولو مفيش حاجة بنسيبها false.
func jUncoded(_ json: [String: Any]) -> Bool {
    let keys = ["has_uncoded", "uncoded", "uncoded_items", "uncoded_count",
                "has_uncoded_lines", "uncoded_lines"]
    for key in keys {
        guard let value = json[key] else { continue }
        if let number = value as? NSNumber { return number.intValue > 0 }
        if let list = value as? [Any] { return !list.isEmpty }
        if let text = value as? String {
            let clean = text.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            return !clean.isEmpty && clean != "false" && clean != "0"
        }
    }
    return false
}

func jBool(_ v: Any?) -> Bool {
    if let b = v as? Bool { return b }
    if let n = v as? NSNumber { return n.boolValue }
    if let s = v as? String { return s == "1" || s.lowercased() == "true" }
    return false
}

// MARK: - فاتورة عليها مذكرة في Fly

struct Memo: Identifiable, Equatable {
    let id: Int
    var time = ""
    var customer = ""
    var memo = ""
    var net: Double = 0
    var total: Double = 0
    var discount: Double = 0
    var isReturn = false
    // بتيجي من البرنامج على الكمبيوتر لما الفاتورة دي اتعملت واتطبعت قبل كده
    var printed = false
    var printedAt = ""
    var invoiceNumber = 0
    /// اليوم اللي المذكرة فيه زي ما السيرفر بيقوله (1.0.47+)
    var date = ""

    init(json: [String: Any] = [:]) {
        id = jInt(json["id"])
        time = jStr(json["time"])
        customer = jStr(json["customer"])
        memo = jStr(json["memo"])
        net = jDbl(json["net"])
        total = jDbl(json["total"])
        discount = jDbl(json["discount"])
        isReturn = jBool(json["is_return"])
        printedAt = jStr(json["printed_at"])
        printed = jBool(json["printed"]) || !printedAt.isEmpty
        invoiceNumber = jInt(json["number"])
        date = jStr(json["date"])
    }

    /// مفتاح اليوم: حقل date من السيرفر، وإلا من وقت المذكرة
    var dayKey: String { date.isEmpty ? Format.dayKey(time) : date }
}

// MARK: - أصناف الكمبيوتر (اقتراحات اسم الصنف)

struct ItemSuggestion: Identifiable, Equatable {
    var name = ""
    var price: Double = 0
    var count = 0
    var lastUsed = ""
    /// مفتاح البحث محسوب مرة واحدة، عشان الفلترة تكون سريعة مع ٥٠٠٠ صنف
    var key = ""

    var id: String { name }

    init(json: [String: Any] = [:]) {
        name = jStr(json["name"]).trimmingCharacters(in: .whitespacesAndNewlines)
        price = jDbl(json["price"])
        count = jInt(json["count"])
        lastUsed = jStr(json["last_used"])
        key = ItemSuggestion.searchKey(name)
    }

    /// مفتاح المقارنة: تشكيل بيتشال، وة=ه، وأ/إ/آ=ا، وى=ي، وحروف صغيرة
    static func searchKey(_ raw: String) -> String {
        var out = ""
        for ch in raw.trimmingCharacters(in: .whitespacesAndNewlines) {
            switch ch {
            case "أ", "إ", "آ", "ٱ":
                out.append("ا")
            case "ة":
                out.append("ه")
            case "ى":
                out.append("ي")
            case "ؤ":
                out.append("و")
            case "ئ":
                out.append("ي")
            case "\u{064B}"..."\u{0652}", "\u{0640}":
                continue
            default:
                out.append(ch)
            }
        }
        return out.lowercased()
    }
}

// MARK: - سطر في فاتورة Fly

struct TicketLine: Identifiable, Equatable {
    let id = UUID()
    var name = ""
    var packs = 0
    var units = 0
    var price: Double = 0
    var value: Double = 0

    init(json: [String: Any] = [:]) {
        name = jStr(json["name"])
        packs = jInt(json["packs"])
        units = jInt(json["units"])
        price = jDbl(json["price"])
        value = jDbl(json["value"])
    }
}

struct TicketHead: Equatable {
    var id = 0
    var time = ""
    var customer = ""
    var memo = ""
    var net: Double = 0
    var total: Double = 0
    var isReturn = false

    init(json: [String: Any] = [:]) {
        id = jInt(json["id"])
        time = jStr(json["time"])
        customer = jStr(json["customer"])
        memo = jStr(json["memo"])
        net = jDbl(json["net"])
        total = jDbl(json["total"])
        isReturn = jBool(json["is_return"])
    }
}

// MARK: - صف في صفحة General (بيتعدّل على الموبايل)

struct GeneralRow: Identifiable, Equatable {
    var id = UUID()
    var name = ""
    var qty = "1"
    var type = "Box"
    var price = ""

    init() {}

    init(item: InvoiceItem) {
        name = item.name
        let quantity = Format.clean(item.qty)
        qty = quantity.isEmpty ? "1" : quantity
        type = item.type.trimmingCharacters(in: .whitespaces).isEmpty ? "Box" : item.type
        price = Format.clean(Format.money(item.price))
    }

    init(json: [String: Any]) {
        name = jStr(json["name"])
        let q = Format.clean(jStr(json["qty"]))
        qty = q.isEmpty ? "1" : q
        let t = jStr(json["type"]).trimmingCharacters(in: .whitespaces)
        type = t.isEmpty ? "Box" : t
        price = Format.clean(jStr(json["price"]))
    }

    /// الكمية ممكن تكون «2» أو «2/1» (علبتين ووحدة) — المجموع هو اللي بيتحسب
    var quantityValue: Double { Format.quantity(qty) }

    var lineTotal: Double {
        let q = quantityValue, p = Format.number(price)
        return (q > 0 && p > 0) ? (q * p) : 0
    }

    /// صفر أو أقل = مش مسموح (نفس شرط السيرفر: أكبر من صفر، فالكسر مسموح)
    var quantityInvalid: Bool { quantityValue <= 0 }

    var payload: [String: Any] {
        ["name": name.trimmingCharacters(in: .whitespacesAndNewlines),
         "qty": qty.isEmpty ? "0" : qty,
         "type": type,
         "price": price.isEmpty ? "0" : price]
    }
}

// MARK: - الفاتورة كاملة زي ما السيرفر بيرجّعها

struct TicketDetail: Equatable {
    var head = TicketHead()
    var memo = ""
    var account = ""
    var lines: [TicketLine] = []
    var rows: [GeneralRow] = []
    var skipped = 0
    var isTwin = false
    var returned = false
    var isReturn = false
    var total: Double = 0

    init(json: [String: Any] = [:]) {
        head = TicketHead(json: jObj(json["ticket"]))
        memo = jStr(json["memo"])
        account = jStr(json["account"])
        lines = jArr(json["lines"]).map { TicketLine(json: $0) }
        rows = jArr(json["rows"]).map { GeneralRow(json: $0) }
        skipped = jInt(json["skipped"])
        isTwin = jBool(json["is_twin"])
        returned = jBool(json["returned"])
        isReturn = jBool(json["is_return"])
        total = jDbl(json["total"])
    }

    /// اسم العميل الافتراضي: اسم المريض (المذكرة) لحسابات المستشفى/التأمين، وإلا اسم الحساب
    var clientDefault: String {
        let memoText = memo.trimmingCharacters(in: .whitespacesAndNewlines)
        if isTwin && !memoText.isEmpty { return memoText }
        return account.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

// MARK: - نتيجة الإنشاء

struct CreatedInvoice: Equatable {
    var number = 0
    var total: Double = 0
    var items = 0
    var duplicate = false
    var skipped = 0
    var printRequested = false
    var printOK = false
    var printMessage = ""

    init(json: [String: Any] = [:]) {
        number = jInt(json["number"])
        total = jDbl(json["total"])
        items = jInt(json["items"])
        duplicate = jBool(json["duplicate"])
        skipped = jInt(json["skipped"])
        if let printed = json["print"] as? [String: Any] {
            printRequested = true
            printOK = jBool(printed["ok"])
            printMessage = jStr(printed["message"])
        }
    }
}

// MARK: - السجل (آخر الفواتير)

/// الفاتورة اللي السيرفر شاف إنها مكررة (1.0.67+): الحارس بيقارن نفس البصمة أو نفس رقم الموافقة جوه نفس الشركة.
struct DuplicateInfo: Equatable {
    var kind = ""
    var number = 0
    var patient = ""
    var time = ""

    init(json: [String: Any] = [:]) {
        kind = jStr(json["kind"])
        number = jInt(json["number"])
        patient = jStr(json["patient"])
        time = jStr(json["time"])
    }

    var isEmpty: Bool { number == 0 && patient.isEmpty && time.isEmpty }
}

/// موافقة الفاتورة على الكمبيوتر (1.0.65+). null معناها مفيش موافقة للفاتورة دي.
struct Approval: Equatable {
    var name = ""
    var size = 0
    var daysLeft = 0
    /// نسبي جوه السيرفر، بيتفتح بالكود زي أي طلب
    var url = ""

    init?(json: Any?) {
        guard let dict = json as? [String: Any] else { return nil }
        let path = jStr(dict["url"])
        guard !path.isEmpty else { return nil }
        name = jStr(dict["name"])
        size = jInt(dict["size"])
        daysLeft = jInt(dict["days_left"])
        url = path
    }
}

struct HistoryItem: Identifiable, Equatable {
    var number = 0
    var patient = ""
    var date = ""
    var time = ""
    var total: Double = 0
    var exists = false
    var printed = false
    var printedAt = ""
    var approval: Approval?

    var id: Int { number }

    init(json: [String: Any] = [:]) {
        number = jInt(json["number"])
        patient = jStr(json["patient"])
        date = jStr(json["date"])
        time = jStr(json["time"])
        total = jDbl(json["total"])
        exists = jBool(json["exists"])
        printedAt = jStr(json["printed_at"])
        printed = jBool(json["printed"]) || !printedAt.isEmpty
        approval = Approval(json: json["approval"])
    }
}

// MARK: - الحسابات اللي عليها مذكرات (زراير الفلتر)

struct AccountFilter: Identifiable, Equatable {
    var name = ""
    var count = 0

    var id: String { name }

    init(json: [String: Any] = [:]) {
        name = jStr(json["name"])
        count = jInt(json["count"])
    }
}

// MARK: - بيانات السيرفر

struct ServerInfo: Equatable {
    var app = ""
    var version = ""
    var pharmacy = ""
    var units: [String] = []
    var time = ""

    init(json: [String: Any] = [:]) {
        app = jStr(json["app"])
        version = jStr(json["version"])
        pharmacy = jStr(json["pharmacy"])
        time = jStr(json["time"])
        units = (json["units"] as? [Any])?.map { jStr($0) } ?? []
        units = units.filter { !$0.isEmpty }
    }
}
