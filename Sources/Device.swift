import SwiftUI

// MARK: - صلاحيات الجهاز (سيرفر 1.1.29+)

/// اللي الجهاز مسموح له بيه. السجل متاح دايمًا.
struct DeviceAllow: Equatable {
    var today = true
    var invoices = true

    init(today: Bool = true, invoices: Bool = true) {
        self.today = today
        self.invoices = invoices
    }

    init(json: [String: Any] = [:]) {
        if json["today"] != nil { today = jBool(json["today"]) }
        if json["invoices"] != nil { invoices = jBool(json["invoices"]) }
    }

    var anyAllowed: Bool { today || invoices }
}

/// رد /api/device/hello
struct DeviceHello {
    var key = ""
    var allow = DeviceAllow()

    init(json: [String: Any] = [:]) {
        key = jStr(json["key"])
        allow = DeviceAllow(json: jObj(json["allow"]))
    }
}

// MARK: - بوابة «راجع قبل الطباعة» (409 review_confirm)

struct ReviewGate: Identifiable {
    let id = UUID()
    var message = ""
    var reasons: [String] = []
    var numbers: [Int] = []

    init(json: [String: Any] = [:]) {
        message = jStr(json["message"])
        let review = json["review"]
        if let list = review as? [[String: Any]] {
            for row in list {
                let number = jInt(row["number"])
                if number > 0 { numbers.append(number) }
                var text = jStr(row["reason"])
                if text.isEmpty { text = jStr(row["message"]) }
                if text.isEmpty { text = jStr(row["text"]) }
                if !text.isEmpty {
                    reasons.append(number > 0 ? "#\(number) · \(text)" : text)
                } else if number > 0 {
                    reasons.append("#\(number)")
                }
            }
        } else if let list = review as? [String] {
            reasons = list.filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        } else if let numbersOnly = review as? [NSNumber] {
            numbers = numbersOnly.map { $0.intValue }
            reasons = numbers.map { "#\($0)" }
        } else if let dict = review as? [String: Any] {
            if let list = dict["reasons"] as? [String] {
                reasons = list.filter { !$0.isEmpty }
            } else if let list = dict["items"] as? [[String: Any]] {
                reasons = list.map { jStr($0["reason"]) }.filter { !$0.isEmpty }
            }
        }
        if reasons.isEmpty && !message.isEmpty { reasons = [message] }
    }

    var isEmpty: Bool { reasons.isEmpty && numbers.isEmpty && message.isEmpty }
}

// MARK: - حارس المراقبة

struct WatchHealth {
    var noPDFToday = false
    var message = ""

    init(json: [String: Any] = [:]) {
        let guardBox = jObj(json["guard"])
        noPDFToday = jBool(guardBox["no_pdf_today"])
        message = jStr(json["message"])
        if message.isEmpty { message = jStr(guardBox["message"]) }
    }
}

// MARK: - شاشة المراجعة

/// عنصر في /api/review: الأسباب نصوص جاهزة من السيرفر
struct ReviewItem: Identifiable {
    let id = UUID()
    var number = 0
    var patient = ""
    var company = ""
    var date = ""
    var total = ""
    var approvalNo = ""
    var reasons: [String] = []

    init(json: [String: Any] = [:]) {
        number = jInt(json["number"])
        patient = jStr(json["patient"])
        company = jStr(json["company"])
        date = jStr(json["date"])
        total = jStr(json["total"])
        approvalNo = jStr(json["approval_no"])
        reasons = jStrList(json["reasons"])
    }
}

struct ReviewBoard {
    var count = 0
    var items: [ReviewItem] = []

    init(json: [String: Any] = [:]) {
        count = jInt(json["count"])
        items = jArr(json["items"]).map { ReviewItem(json: $0) }
        if count == 0 { count = items.count }
    }
}

// MARK: - إعادة محاولة ملف فشل

/// حقل `retry` في سطر المشكلة: يا إما `path` لـ /api/auto/retry، يا إما أكواد لـ /api/fly/retry
struct RetryTicket {
    var path = ""
    var ticketIDs: [Int] = []

    init(json: [String: Any] = [:]) {
        path = jStr(json["path"])
        if let list = json["ticket_ids"] as? [Any] {
            ticketIDs = list.map { jInt($0) }.filter { $0 > 0 }
        }
        if ticketIDs.isEmpty {
            let one = jInt(json["ticket_id"])
            if one > 0 { ticketIDs = [one] }
        }
    }

    var isFly: Bool { path.isEmpty && !ticketIDs.isEmpty }
    var isValid: Bool { !path.isEmpty || !ticketIDs.isEmpty }
}

struct RetryOutcome {
    var number = 0
    var status = ""
    var reason = ""

    init(json: [String: Any] = [:]) {
        number = jInt(json["number"])
        status = jStr(json["status"])
        reason = jStr(json["reason"])
    }

    var note: String {
        if !reason.isEmpty { return reason }
        switch status {
        case "converted": return number > 0 ? "اتحوّلت #\(number)" : "اتحوّلت"
        case "duplicate": return number > 0 ? "مكررة زي #\(number)" : "مكررة"
        case "failed": return "لسه فاشلة"
        default: return number > 0 ? "#\(number)" : ""
        }
    }
}

// MARK: - النداءات

extension ApiClient {

    /// تسجيل الجهاز: بيبعت المفتاح المحفوظ، وأول مرة بيتبعت فاضي
    func deviceHello(key: String) async throws -> DeviceHello {
        let body: [String: Any] = ["key": key, "name": "iPhone", "type": "ios"]
        return DeviceHello(json: try await call("/api/device/hello", method: "POST", body: body))
    }

    func deviceMe() async throws -> DeviceAllow {
        DeviceAllow(json: try await call("/api/device/me"))
    }

    /// إعادة محاولة ملف فشل: مسار لـ auto، أو أكواد مذكرات لـ fly
    func retryFile(_ ticket: RetryTicket) async throws -> RetryOutcome {
        if ticket.isFly {
            let body: [String: Any] = ["ticket_ids": ticket.ticketIDs]
            return RetryOutcome(json: try await call("/api/fly/retry", method: "POST", body: body))
        }
        let body: [String: Any] = ["path": ticket.path]
        return RetryOutcome(json: try await call("/api/auto/retry", method: "POST", body: body))
    }

    func watchHealth() async throws -> WatchHealth {
        WatchHealth(json: try await call("/api/watch/health"))
    }

    func reviewBoard() async throws -> ReviewBoard {
        ReviewBoard(json: try await call("/api/review"))
    }

    /// بيرجّع عدد اللي فاضل في المراجعة
    @discardableResult
    /// شيل فشل قراءة أو رجّعه (1.1.34). الـ id هو الحاكم، والمسار بديل.
    @discardableResult
    func dismissFailure(id: String, path: String, dismissed: Bool) async throws -> [String: Any] {
        var body: [String: Any] = ["dismissed": dismissed]
        if !id.isEmpty {
            body["id"] = id
        } else if !path.isEmpty {
            body["path"] = path
        } else {
            throw ApiError(status: 0, code: "dismiss_needs_id", message: "مفيش معرّف للسطر ده.")
        }
        return try await call("/api/auto/dismiss", method: "POST", body: body)
    }

    /// قايمة المشالين، الأحدث الأول
    func dismissedFailures(limit: Int = 200) async throws -> [ArchivedFailure] {
        let data = try await call("/api/auto/dismissed", query: ["limit": String(limit)])
        return jArr(data["items"]).map { ArchivedFailure(json: $0) }
    }

    func reviewDone(_ number: Int) async throws -> Int {
        let data = try await call("/api/review/\(number)/done", method: "POST", body: [:])
        return jInt(data["count"])
    }
}
