import Foundation

/// صلاحية التثبيت: تاريخ انتهاء الشهادة اللي Sideloadly حطها على التطبيق.
/// الأدق: ملف التثبيت المدمج (embedded.mobileprovision) اللي جوه الـ .app نفسه.
/// لو مش موجود (نسخة مش موقّعة/سيمولاتور): تقديري = تاريخ تنزيل التطبيق + 7 أيام.
enum Signing {

    enum Source {
        case profile
        case estimated

        var label: String {
            switch self {
            case .profile: return "من ملف التثبيت"
            case .estimated: return "تقديري: تاريخ التثبيت + 7 أيام"
            }
        }
    }

    struct Info {
        let expires: Date
        let source: Source

        /// فرق الأيام بين النهاردة ويوم الانتهاء (يوم الانتهاء نفسه = 0)
        var daysLeft: Int {
            let calendar = Calendar.current
            let today = calendar.startOfDay(for: Date())
            let end = calendar.startOfDay(for: expires)
            return calendar.dateComponents([.day], from: today, to: end).day ?? 0
        }

        var isExpired: Bool { expires.timeIntervalSinceNow <= 0 }

        /// التحذير الأحمر: يومين أو أقل
        var isCritical: Bool { isExpired || daysLeft <= 2 }

        var remainingText: String {
            if isExpired { return "الصلاحية خلصت" }
            switch daysLeft {
            case 0: return "بينتهي النهاردة"
            case 1: return "فاضل يوم واحد"
            case 2: return "فاضل يومين"
            case 3...10: return "فاضل \(daysLeft) أيام"
            default: return "فاضل \(daysLeft) يوم"
            }
        }

        /// «7 أيام» للتاج الصغير اللي فوق
        var shortText: String {
            if isExpired { return "خلصت" }
            switch daysLeft {
            case 0: return "النهاردة"
            case 1: return "يوم واحد"
            case 2: return "يومين"
            case 3...10: return "\(daysLeft) أيام"
            default: return "\(daysLeft) يوم"
            }
        }

        var hint: String {
            if isCritical {
                return "ثبّته تاني من Sideloadly قبل ما يقف، وإلا التطبيق مش هيفتح."
            }
            return "التطبيق بيقف بعد المدة دي، وبيرجع يشتغل لما تثبّته تاني من Sideloadly."
        }

        var dateText: String {
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.dateFormat = "dd/MM/yyyy"
            return formatter.string(from: expires)
        }
    }

    /// بتتحسب مرة واحدة أول ما التطبيق يستخدمها
    static let current: Info? = load()

    // MARK: - القراية

    private static func load() -> Info? {
        if let date = profileExpiry() {
            return Info(expires: date, source: .profile)
        }
        if let installed = bundleCreationDate() {
            return Info(expires: installed.addingTimeInterval(7 * 24 * 60 * 60), source: .estimated)
        }
        return nil
    }

    /// ملف التثبيت: CMS فيه plist نصي جواه. بناخد من <?xml> لـ </plist> ونقراه.
    private static func profileExpiry() -> Date? {
        guard let path = Bundle.main.path(forResource: "embedded", ofType: "mobileprovision"),
              let data = try? Data(contentsOf: URL(fileURLWithPath: path)) else { return nil }
        guard let start = data.range(of: Data("<?xml".utf8)) else { return nil }
        guard let end = data.range(of: Data("</plist>".utf8), in: start.lowerBound..<data.endIndex) else { return nil }
        let plistData = data.subdata(in: start.lowerBound..<end.upperBound)
        guard let plist = try? PropertyListSerialization.propertyList(from: plistData, options: [], format: nil),
              let dict = plist as? [String: Any],
              let date = dict["ExpirationDate"] as? Date else { return nil }
        return date
    }

    private static func bundleCreationDate() -> Date? {
        let attributes = try? FileManager.default.attributesOfItem(atPath: Bundle.main.bundlePath)
        return attributes?[.creationDate] as? Date
    }
}
