import Foundation

// MARK: - سطر محتجز (مبيعات غير مشفّرة)

struct HeldLine: Identifiable {
    let id = UUID()
    var name = ""
    var packs = 0
    var units = 0
    var qty = 0
    var price: Double = 0

    init(json: [String: Any] = [:]) {
        name = jStr(json["name"])
        packs = jInt(json["packs"])
        units = jInt(json["units"])
        qty = jInt(json["qty"])
        price = jDbl(json["price"])
    }

    var detailText: String {
        var bits: [String] = []
        if packs > 0 { bits.append("\(packs) علبة") }
        if units > 0 { bits.append("\(units) وحدة") }
        if bits.isEmpty && qty > 0 { bits.append("الكمية \(qty)") }
        if price > 0 { bits.append("\(Format.money(price)) ج") }
        return bits.joined(separator: " · ")
    }
}

// MARK: - صف نتيجة تحويل مجموعة مذكرات

struct BatchResultRow: Identifiable {
    var ticketID = 0
    var status = ""            // printed | converted | held | failed
    var number = 0
    var patient = ""
    var company = ""
    var total: Double = 0
    var duplicate = false
    var heldLines: [HeldLine] = []
    var reason = ""
    var error = ""

    var id: Int { ticketID }

    init(json: [String: Any] = [:]) {
        ticketID = jInt(json["ticket_id"])
        status = jStr(json["status"])
        number = jInt(json["number"])
        patient = jStr(json["patient"])
        company = jStr(json["company"])
        total = jDbl(json["total"])
        duplicate = jBool(json["duplicate"])
        heldLines = jArr(json["held_lines"]).map { HeldLine(json: $0) }
        reason = jStr(json["reason"])
        error = jStr(json["error"])
    }

    var isHeld: Bool { status == "held" }
    var isFailed: Bool { status == "failed" }
    var isPrinted: Bool { status == "printed" }
    /// حارس التكرار (1.0.67+): السيرفر ماعملش الفاتورة وبيستنى تأكيد
    var isDuplicate: Bool { status == "duplicate" }

    var problemText: String {
        if !error.isEmpty { return error }
        return reason
    }
}

// MARK: - نتيجة التحويل الجماعي

struct BatchOutcome: Identifiable {
    let id = UUID()
    var results: [BatchResultRow] = []
    var printed = 0
    var converted = 0
    var held = 0
    var failed = 0
    var size = ""
    var requested = ""
    var paper = ""
    var sheets = 0
    var message = ""

    init(json: [String: Any] = [:]) {
        results = jArr(json["results"]).map { BatchResultRow(json: $0) }
        printed = jInt(json["printed"])
        converted = jInt(json["converted"])
        held = jInt(json["held"])
        failed = jInt(json["failed"])
        size = jStr(json["size"])
        requested = jStr(json["requested"])
        paper = jStr(json["paper"])
        sheets = jInt(json["sheets"])
        message = jStr(json["message"])
        // لو السيرفر مابعتش العدادات خالص، بنحسبها من الصفوف. لو بعت صفر، الصفر هو الصح.
        if json["printed"] == nil { printed = results.filter { $0.status == "printed" }.count }
        if json["converted"] == nil { converted = results.filter { $0.status == "converted" }.count }
        if json["held"] == nil { held = results.filter { $0.status == "held" }.count }
        if json["failed"] == nil { failed = results.filter { $0.status == "failed" }.count }
    }

    var heldRows: [BatchResultRow] { results.filter { $0.status == "held" } }
    var failedRows: [BatchResultRow] { results.filter { $0.status == "failed" } }
    var duplicateRows: [BatchResultRow] { results.filter { $0.status == "duplicate" } }

    /// المقاس اللي طُلب، ولو مش موجود نرجع لكود المقاس اللي السيرفر رجّعه
    var requestedLabel: String {
        requested.isEmpty ? sizeLabel : PrintPrefs.label(requested)
    }

    var sizeLabel: String { PrintPrefs.label(size) }
}

// MARK: - النداء

extension ApiClient {
    /// تحويل مجموعة مذكرات Fly مرة واحدة، وطباعة اللي يتحوّل
    func batchConvert(ticketIDs: [Int], print doPrint: Bool, size: String,
                      confirmDuplicate: Bool = false) async throws -> BatchOutcome {
        var body: [String: Any] = ["ticket_ids": ticketIDs, "print": doPrint, "size": size]
        if confirmDuplicate { body["confirm_duplicate"] = true }
        return BatchOutcome(json: try await call("/api/fly/invoices", method: "POST", body: body))
    }
}
