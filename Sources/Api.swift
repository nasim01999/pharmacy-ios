import Foundation

struct ApiError: LocalizedError {
    var status: Int = 0
    var code: String = ""
    var message: String = ""
    var fields: [EditProblem] = []
    var payload: [String: Any] = [:]      // الرد كامل، للحاجات الخاصة زي المحتجز

    var errorDescription: String? { message }
    var isUnauthorized: Bool { status == 401 }
    var isThrottled: Bool { status == 429 }
}

/// كل الطلبات للسيرفر اللي جوه برنامج الكمبيوتر (core/mobile_server.py).
/// نفس البروتوكول: Authorization: Bearer <كود الدخول>، والرد دايمًا {ok, ...} أو {ok:false, error, message}.
final class ApiClient {

    let base: String
    let token: String
    /// مفتاح الجهاز (1.1.29+). بيتبعت في كل طلب بعد /api/device/hello
    var deviceKey = ""
    private let session: URLSession

    init(base: String, token: String, requestTimeout: TimeInterval = 150, resourceTimeout: TimeInterval = 200) {
        self.base = base
        self.token = token
        let cfg = URLSessionConfiguration.ephemeral
        // الطباعة على الكمبيوتر بيعملها السيرفر ويستنى الطابعة (لحد دقيقتين)، فالمهلة طويلة عن قصد.
        // جرّب الاتصال بقى بيمشي بمهلة قصيرة (Session.connect) عشان العنوان الغلط يبان على طول.
        cfg.timeoutIntervalForRequest = requestTimeout
        cfg.timeoutIntervalForResource = resourceTimeout
        cfg.waitsForConnectivity = false
        cfg.requestCachePolicy = .reloadIgnoringLocalCacheData
        cfg.httpShouldSetCookies = false
        self.session = URLSession(configuration: cfg)
    }

    // MARK: - بناء الطلب

    private func makeURL(_ path: String, _ query: [String: String]) -> URL? {
        guard var comps = URLComponents(string: base + path) else { return nil }
        if !query.isEmpty {
            comps.queryItems = query.map { URLQueryItem(name: $0.key, value: $0.value) }
        }
        return comps.url
    }

    private func makeRequest(_ url: URL, method: String, body: [String: Any]?, authorized: Bool) -> URLRequest {
        var req = URLRequest(url: url)
        req.httpMethod = method
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        req.setValue("no-store", forHTTPHeaderField: "Cache-Control")
        req.setValue("2", forHTTPHeaderField: "X-Client-Version")
        if !deviceKey.isEmpty { req.setValue(deviceKey, forHTTPHeaderField: "X-Device-Key") }
        if authorized {
            req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        if let body = body {
            req.setValue("application/json; charset=utf-8", forHTTPHeaderField: "Content-Type")
            req.httpBody = try? JSONSerialization.data(withJSONObject: body, options: [])
        }
        return req
    }

    // MARK: - طلب JSON

    func call(_ path: String,
              method: String = "GET",
              query: [String: String] = [:],
              body: [String: Any]? = nil,
              authorized: Bool = true) async throws -> [String: Any] {
        guard let url = makeURL(path, query) else {
            throw ApiError(status: 0, code: "bad_url", message: "عنوان الكمبيوتر مش صح")
        }
        let req = makeRequest(url, method: method, body: body, authorized: authorized)
        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: req)
        } catch let err as URLError {
            throw ApiError(status: 0, code: "unreachable", message: ApiClient.networkMessage(err))
        } catch {
            throw ApiError(status: 0, code: "unreachable", message: "مش قادر أوصل للكمبيوتر")
        }
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        let parsed = ((try? JSONSerialization.jsonObject(with: data)) as? [String: Any]) ?? [:]
        if parsed.isEmpty {
            throw ApiError(status: status, code: "bad_response", message: "رد غير مفهوم من الكمبيوتر (\(status))")
        }
        if status >= 400 || !jBool(parsed["ok"]) {
            let text = jStr(parsed["message"]).trimmingCharacters(in: .whitespacesAndNewlines)
            throw ApiError(status: status, code: jStr(parsed["error"]),
                           message: text.isEmpty ? "خطأ من الكمبيوتر (\(status))" : text,
                           fields: jArr(parsed["fields"]).map { EditProblem(json: $0) },
                           payload: parsed)
        }
        return parsed
    }

    // MARK: - الملفات

    func pdf(_ number: Int) async throws -> Data {
        guard let url = makeURL("/api/invoice/\(number)/pdf", [:]) else {
            throw ApiError(status: 0, code: "bad_url", message: "عنوان الكمبيوتر مش صح")
        }
        var req = makeRequest(url, method: "GET", body: nil, authorized: true)
        req.setValue("application/pdf", forHTTPHeaderField: "Accept")
        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: req)
        } catch let err as URLError {
            throw ApiError(status: 0, code: "unreachable", message: ApiClient.networkMessage(err))
        } catch {
            throw ApiError(status: 0, code: "unreachable", message: "مش قادر أوصل للكمبيوتر")
        }
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        if status >= 400 || data.isEmpty {
            let parsed = ((try? JSONSerialization.jsonObject(with: data)) as? [String: Any]) ?? [:]
            let text = jStr(parsed["message"])
            throw ApiError(status: status, code: jStr(parsed["error"]),
                           message: text.isEmpty ? "ملف الفاتورة مش موجود" : text)
        }
        return data
    }

    /// موافقة الفاتورة (1.0.65+). الرابط جاي نسبي جوه السيرفر، فبنجيبه بالكود زي أي طلب.
    func approvalPDF(_ path: String) async throws -> Data {
        let full = path.hasPrefix("http") ? path : base + path
        guard let url = URL(string: full) else {
            throw ApiError(status: 0, code: "bad_url", message: "رابط الموافقة مش صح")
        }
        var req = makeRequest(url, method: "GET", body: nil, authorized: true)
        req.setValue("application/pdf", forHTTPHeaderField: "Accept")
        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: req)
        } catch let err as URLError {
            throw ApiError(status: 0, code: "unreachable", message: ApiClient.networkMessage(err))
        } catch {
            throw ApiError(status: 0, code: "unreachable", message: "مش قادر أوصل للكمبيوتر")
        }
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        if status >= 400 || data.isEmpty {
            throw ApiError(status: status, code: "approval_missing",
                           message: status == 404 ? "الموافقة مش موجودة على الكمبيوتر" : "مش قادر أفتح الموافقة (\(status))")
        }
        return data
    }

    // MARK: - رسايل الشبكة

    static func networkMessage(_ err: URLError) -> String {
        switch err.code {
        case .timedOut:
            return "الكمبيوتر مش بيرد. اتأكد إن البرنامج مفتوح وسيرفر الموبايل شغال."
        case .notConnectedToInternet:
            return "مش قادر أوصل للكمبيوتر. اتأكد إنك على نفس الواي فاي."
        case .cannotFindHost, .cannotConnectToHost, .networkConnectionLost,
             .cannotLoadFromNetwork, .dnsLookupFailed:
            return "مش قادر أوصل للكمبيوتر. اتأكد إنك على نفس الواي فاي وإن العنوان صح."
        case .appTransportSecurityRequiresSecureConnection:
            return "الاتصال اتقفل. اتأكد إن التطبيق متثبّت من النسخة الصح."
        default:
            return "مش قادر أوصل للكمبيوتر. جرّب تاني."
        }
    }
}

// MARK: - نفس الـ API بس بصيغة مفهومة للتطبيق

extension ApiClient {

    func ping() async throws -> ServerInfo {
        ServerInfo(json: try await call("/api/ping", authorized: false))
    }

    /// نبضة الجهاز (1.1.45): بينج بالتوكن ومفتاح الجهاز، عشان الكمبيوتر يشوف الموبايل متصل.
    /// الفشل بيتبلع، واللي بعده بيجرّب في النبضة الجاية.
    func beat() async {
        _ = try? await call("/api/ping", authorized: true)
    }

    /// بينج سريع لنقطة الاتصال اللي فوق: مهلة قصيرة عشان ماتعلّقش الشاشة
    func quickPing(timeout: TimeInterval = 4) async -> Bool {
        let probe = ApiClient(base: base, token: token, requestTimeout: timeout, resourceTimeout: timeout + 2)
        probe.deviceKey = deviceKey
        do {
            _ = try await probe.ping()
            return true
        } catch {
            return false
        }
    }

    /// اسم بارامتر «كل البيعات». الكمبيوتر لسه بيضيفه، وبنبعته بس لما التبديل يتفتح،
    /// فلو النسخة على الكمبيوتر مش عارفاه بترجّع الافتراضي (اللي فيها ملاحظات).
    static let allSalesKey = "all"

    func memos(query text: String, company: String, date: String = "", limit: Int = 200,
               allSales: Bool = false) async throws -> [Memo] {
        var q: [String: String] = ["limit": String(limit)]
        if allSales { q[ApiClient.allSalesKey] = "1" }
        let clean = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if !clean.isEmpty { q["q"] = clean }
        if !company.isEmpty { q["company"] = company }
        if !date.isEmpty { q["date"] = date }
        let data = try await call("/api/fly/memos", query: q)
        return jArr(data["items"]).map { Memo(json: $0) }
    }

    /// أيام مذكرات Fly (1.0.47+): تاريخ السيرفر + كل يوم بعدده وإجماليه والمحوّل والمطبوع
    func flyDays(limit: Int = 60) async throws -> (today: String, days: [DaySummary]) {
        let data = try await call("/api/fly/days", query: ["limit": String(limit)])
        return (jStr(data["today"]), jArr(data["days"]).map { DaySummary(json: $0) })
    }

    /// أصناف الكمبيوتر: الاسم والسعر وعدد مرات الاستخدام (1.0.45+)
    func items() async throws -> [ItemSuggestion] {
        let data = try await call("/api/items")
        return jArr(data["items"]).map { ItemSuggestion(json: $0) }.filter { !$0.name.isEmpty }
    }

    func accounts() async throws -> [AccountFilter] {
        let data = try await call("/api/fly/accounts")
        return jArr(data["items"]).map { AccountFilter(json: $0) }.filter { !$0.name.isEmpty }
    }

    func ticket(_ id: Int) async throws -> TicketDetail {
        TicketDetail(json: try await call("/api/fly/ticket/\(id)"))
    }

    func createInvoice(ticketID: Int, rows: [[String: Any]], client: String, print doPrint: Bool, size: String,
                       confirmDuplicate: Bool = false) async throws -> CreatedInvoice {
        var body: [String: Any] = [
            "ticket_id": ticketID,
            "rows": rows,
            "client": client,
            "print": doPrint,
            "size": size
        ]
        if rows.isEmpty { body.removeValue(forKey: "rows") }
        // حارس التكرار (1.0.67+): بنبعتها بس بعد ما هو يوافق
        if confirmDuplicate { body["confirm_duplicate"] = true }
        let data = try await call("/api/general/invoice", method: "POST", body: body)
        return CreatedInvoice(json: data)
    }

    func printInvoice(_ number: Int, size: String, confirm: Bool? = nil) async throws -> String {
        var body: [String: Any] = ["size": size]
        // ثلاثي: مش موجود = زي الأول، false = بوابة المراجعة، true = أكّد واطبع
        if let confirm = confirm { body["confirm"] = confirm }
        let data = try await call("/api/invoice/\(number)/print", method: "POST", body: body)
        let message = jStr(data["message"])
        return message.isEmpty ? "اتبعتت للطابعة" : message
    }

    func history(limit: Int = 200) async throws -> [HistoryItem] {
        let data = try await call("/api/history", query: ["limit": String(limit)])
        return jArr(data["items"]).map { HistoryItem(json: $0) }
    }
}
