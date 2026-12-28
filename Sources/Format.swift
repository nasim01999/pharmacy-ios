import Foundation

/// أرقام ونصوص: بيقبل أرقام عربي و«12,5» كفاصلة عشرية زي البرنامج على الكمبيوتر.
enum Format {

    /// «يوم واحد / يومين / 5 أيام / 12 يوم»
    static func days(_ count: Int) -> String {
        switch count {
        case 1: return "يوم واحد"
        case 2: return "يومين"
        case 3...10: return "\(count) أيام"
        default: return "\(count) يوم"
        }
    }

    static func number(_ raw: String) -> Double {
        var s = ""
        for ch in raw.trimmingCharacters(in: .whitespacesAndNewlines) {
            guard let sc = ch.unicodeScalars.first else { continue }
            let v = sc.value
            if v >= 0x0660 && v <= 0x0669 {                 // ٠-٩
                s.append(Character(UnicodeScalar(v - 0x0660 + 0x30)!))
            } else if v >= 0x06F0 && v <= 0x06F9 {          // ۰-۹
                s.append(Character(UnicodeScalar(v - 0x06F0 + 0x30)!))
            } else if ch == "٬" || ch == "\u{00A0}" || ch == " " || ch == "\u{200F}" || ch == "\u{200E}" {
                continue
            } else if ch == "٫" {
                s.append(".")
            } else {
                s.append(ch)
            }
        }
        if s.isEmpty { return 0 }
        if s.contains(",") && s.contains(".") {
            s = s.replacingOccurrences(of: ",", with: "")
        } else if s.contains(",") {
            let parts = s.components(separatedBy: ",")
            if parts.count == 2 && parts[1].count != 3 {
                s = s.replacingOccurrences(of: ",", with: ".")
            } else {
                s = s.replacingOccurrences(of: ",", with: "")
            }
        }
        return Double(s) ?? 0
    }

    static func money(_ value: Double) -> String {
        String(format: "%.2f", value)
    }

    static func moneyText(_ text: String) -> String {
        money(number(text))
    }

    /// «250.0» -> «250» عشان خانات التعديل تبقى نضيفة
    static func clean(_ raw: String) -> String {
        let t = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if t.isEmpty { return "" }
        let d = number(t)
        if d == 0 && t != "0" && t != "0.0" { return t }
        if d == d.rounded() { return String(Int(d)) }
        return money(d)
    }

    /// عنوان الكمبيوتر: بيضيف http:// وبورت 38770 لو ناقصين
    static func normalizeBase(_ raw: String) -> String {
        var s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if s.isEmpty { return "" }
        s = s.replacingOccurrences(of: " ", with: "")
        let lower = s.lowercased()
        if !lower.hasPrefix("http://") && !lower.hasPrefix("https://") {
            s = "http://" + s
        }
        guard let comps = URLComponents(string: s), let host = comps.host, !host.isEmpty else { return "" }
        let scheme = comps.scheme ?? "http"
        let port = comps.port ?? 38770
        return "\(scheme)://\(host):\(port)"
    }

    /// الـ QR فيه الرابط الجاهز http://192.168.1.5:38770/?t=XXXX-XXXX
    static func parseQR(_ raw: String) -> (base: String, token: String) {
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.isEmpty { return ("", "") }
        if text.lowercased().contains("://"), let comps = URLComponents(string: text), let host = comps.host, !host.isEmpty {
            var token = ""
            for item in (comps.queryItems ?? []) {
                let n = item.name.lowercased()
                if n == "t" || n == "token" || n == "code" {
                    token = (item.value ?? "").trimmingCharacters(in: .whitespaces)
                }
            }
            let scheme = comps.scheme ?? "http"
            let base = "\(scheme)://\(host):\(comps.port ?? 38770)"
            return (base, token)
        }
        let base = normalizeBase(text)
        if base.isEmpty { return ("", text) }
        return (base, "")
    }

    /// كمية مركّبة زي «2/1» (علبتين ووحدة) = مجموع الأجزاء
    static func quantity(_ raw: String) -> Double {
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.isEmpty { return 0 }
        if text.contains("/") {
            return text.split(separator: "/").reduce(0) { $0 + number(String($1)) }
        }
        return number(text)
    }

    /// شيل علامات الاتجاه (LRM/RLM) اللي بتيجي مع نصوص السيرفر
    static func stripMarks(_ raw: String) -> String {
        var out = raw
        for mark in ["\u{200E}", "\u{200F}", "\u{202A}", "\u{202B}", "\u{202C}", "\u{2066}", "\u{2067}", "\u{2069}"] {
            out = out.replacingOccurrences(of: mark, with: "")
        }
        return out
    }

    /// «2026-12-25 18:22:05» -> «18:22» (للتاجات القصيرة)
    static func clock(_ raw: String) -> String {
        let text = stripMarks(raw).trimmingCharacters(in: .whitespacesAndNewlines)
        if text.isEmpty { return "" }
        let parts = text.split(separator: " ")
        let time = parts.count >= 2 ? String(parts[1]) : String(parts[0])
        let bits = time.split(separator: ":")
        guard bits.count >= 2 else { return time }
        return "\(bits[0]):\(bits[1])"
    }

    /// «2026-12-25 18:40» أو «25/12/2026 18:40» -> «25/12 · 6:40 م»
    static func shortTime(_ raw: String) -> String {
        let text = stripMarks(raw)
        let parts = text.split(separator: " ")
        guard parts.count == 2 else { return text }
        let first = parts[0]
        var day = ""
        var month = ""
        if first.contains("/") {
            let bits = first.split(separator: "/")
            guard bits.count == 3 else { return text }
            day = String(bits[0])
            month = String(bits[1])
        } else if first.contains("-") {
            let bits = first.split(separator: "-")
            guard bits.count == 3 else { return text }
            day = String(bits[2])
            month = String(bits[1])
        } else {
            return text
        }
        let timeBits = parts[1].split(separator: ":")
        guard timeBits.count >= 2, let hour = Int(timeBits[0]), let minute = Int(timeBits[1]) else { return text }
        let suffix = hour < 12 ? "ص" : "م"
        let h12 = hour % 12 == 0 ? 12 : hour % 12
        return "\(day)/\(month) · \(h12):\(String(format: "%02d", minute)) \(suffix)"
    }

    /// «\u{200e}25/12/2026 18:22\u{200e}» أو «2026-12-25 18:22» -> «2026-12-25»
    static func dayKey(_ raw: String) -> String {
        let text = stripMarks(raw).trimmingCharacters(in: .whitespacesAndNewlines)
        guard let first = text.split(separator: " ").first else { return "" }
        let stamp = String(first)
        if stamp.count == 10 && stamp.split(separator: "-").count == 3 { return stamp }
        let bits = stamp.split(separator: "/")
        if bits.count == 3 {
            let d = String(bits[0])
            let m = String(bits[1])
            let y = String(bits[2])
            let dd = d.count == 1 ? "0" + d : d
            let mm = m.count == 1 ? "0" + m : m
            return "\(y)-\(mm)-\(dd)"
        }
        return ""
    }

    /// تاريخ النهاردة على الموبايل بنفس شكل dayKey
    static func todayKey() -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: Date())
    }

    /// «2026-12-24» -> «النهاردة» / «امبارح» / «الأربعاء 24 ديسمبر»
    static func dayLabel(_ raw: String) -> String {
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let parts = text.split(separator: "-")
        guard parts.count == 3, let year = Int(parts[0]), let month = Int(parts[1]), let day = Int(parts[2]) else {
            return text
        }
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = Locale(identifier: "ar_EG")
        var bits = DateComponents()
        bits.year = year
        bits.month = month
        bits.day = day
        guard let date = calendar.date(from: bits) else { return text }
        if calendar.isDateInToday(date) { return "النهاردة" }
        if calendar.isDateInYesterday(date) { return "امبارح" }
        let weekdays = ["الأحد", "الاثنين", "الثلاثاء", "الأربعاء", "الخميس", "الجمعة", "السبت"]
        let months = ["يناير", "فبراير", "مارس", "أبريل", "مايو", "يونيو",
                      "يوليو", "أغسطس", "سبتمبر", "أكتوبر", "نوفمبر", "ديسمبر"]
        let weekday = calendar.component(.weekday, from: date)
        let name = weekdays[max(0, min(6, weekday - 1))]
        let monthName = months[max(0, min(11, month - 1))]
        let sameYear = calendar.component(.year, from: Date()) == year
        return sameYear ? "\(name) \(day) \(monthName)" : "\(name) \(day) \(monthName) \(year)"
    }
}

/// المقاس اللي اطبع بيه آخر مرة، عشان إعادة الطباعة تطلع بنفس المقاس
enum PrintPrefs {
    private static let key = "pharmacy.print.size"

    static var size: String {
        get {
            let saved = UserDefaults.standard.string(forKey: key) ?? ""
            return saved.isEmpty ? "A5_ON_A4" : saved
        }
        set { UserDefaults.standard.set(newValue, forKey: key) }
    }

    static func label(_ size: String) -> String {
        switch size.uppercased() {
        case "A4": return "A4"
        case "A5": return "A5"
        case "A5_ON_A4": return "A5 على A4"
        case "RECEIPT": return "إيصال"
        case "": return ""
        default: return size
        }
    }
}
