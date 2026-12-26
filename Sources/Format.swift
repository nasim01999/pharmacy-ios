import Foundation

/// أرقام ونصوص: بيقبل أرقام عربي و«12,5» كفاصلة عشرية زي البرنامج على الكمبيوتر.
enum Format {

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

    /// «2026-12-25 18:22:05» -> «18:22» (للتاجات القصيرة)
    static func clock(_ raw: String) -> String {
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.isEmpty { return "" }
        let parts = text.split(separator: " ")
        let time = parts.count >= 2 ? String(parts[1]) : String(parts[0])
        let bits = time.split(separator: ":")
        guard bits.count >= 2 else { return time }
        return "\(bits[0]):\(bits[1])"
    }

    /// «2026-12-25 18:40» -> «25/12 · 6:40 م»
    static func shortTime(_ raw: String) -> String {
        let parts = raw.split(separator: " ")
        guard parts.count == 2 else { return raw }
        let dateBits = parts[0].split(separator: "-")
        let timeBits = parts[1].split(separator: ":")
        guard dateBits.count == 3, timeBits.count >= 2,
              let hour = Int(timeBits[0]), let minute = Int(timeBits[1]) else { return raw }
        let suffix = hour < 12 ? "ص" : "م"
        let h12 = hour % 12 == 0 ? 12 : hour % 12
        return "\(dateBits[2])/\(dateBits[1]) · \(h12):\(String(format: "%02d", minute)) \(suffix)"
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
