import Foundation
import SwiftUI

/// بيانات القوايم: فواتير Fly اللي عليها ملاحظات، الحسابات، السجل، والفاتورة المفتوحة.
final class InvoicesStore: ObservableObject {

    enum LoadState: Equatable {
        case idle
        case loading
        case loaded
        case failed(String)
    }

    @Published var memos: [Memo] = []
    @Published var accounts: [AccountFilter] = []
    @Published var listState: LoadState = .idle
    @Published var query = ""
    @Published var company = ""
    /// «كل البيعات»: مفعّل = كل البيعات، مقفول = بس اللي فيها ملاحظات (الافتراضي)
    @Published var allSales = false

    @Published var history: [HistoryItem] = []
    @Published var historyState: LoadState = .idle

    /// صفحة فواتير Fly: اليوم المختار (فاضي = النهاردة)، وتاريخ السيرفر، وقايمة الأيام
    @Published var flyDay = ""
    @Published var flyToday = ""
    @Published var flyDays: [DaySummary] = []

    /// اليوم اللي بنقراه: اللي اختاره، وإلا النهاردة عند السيرفر، وإلا النهاردة عند الموبايل
    var flySelectedDate: String {
        if !flyDay.isEmpty { return flyDay }
        return flyToday.isEmpty ? Format.todayKey() : flyToday
    }

    /// كاش قصير للقوايم اللي بتتغيّر ببطء: العملاء والأيام.
    /// الرجوع للتاب في خلال دقيقتين مابيبعتش طلب ليهم تاني.
    private static let listCacheWindow: TimeInterval = 120
    private var daysLoadedAt: Date?
    private var accountsLoadedAt: Date?

    private func fresh(_ stamp: Date?) -> Bool {
        guard let stamp = stamp else { return false }
        return Date().timeIntervalSince(stamp) < InvoicesStore.listCacheWindow
    }

    /// قايمة الأيام من السيرفر. لو النسخة على الكمبيوتر قديمة، بنسيبها فاضية
    /// والشاشة بتبنيها من المذكرات اللي معاها.
    func loadFlyDays(api: ApiClient, force: Bool = false) async {
        if !force, !flyDays.isEmpty, fresh(daysLoadedAt) { return }
        guard let result = try? await api.flyDays() else {
            flyDays = []
            return
        }
        if !result.today.isEmpty { flyToday = result.today }
        flyDays = result.days.filter { !$0.date.isEmpty }
        daysLoadedAt = Date()
    }

    @Published private(set) var details: [Int: TicketDetail] = [:]
    @Published private(set) var created: [Int: CreatedInvoice] = [:]

    // MARK: - القايمة

    func loadMemos(api: ApiClient, quiet: Bool = false) async {
        if !quiet { listState = .loading }
        do {
            let items = try await api.memos(query: query, company: company, date: flySelectedDate,
                                            allSales: allSales)
            memos = items
            listState = .loaded
        } catch {
            if Task.isCancelled { return }
            let text = (error as? ApiError)?.message ?? "مش قادر أجيب الفواتير"
            listState = .failed(text)
        }
    }

    func loadAccounts(api: ApiClient, force: Bool = false) async {
        if !force, !accounts.isEmpty, fresh(accountsLoadedAt) { return }
        guard let items = try? await api.accounts() else { return }
        accounts = items
        accountsLoadedAt = Date()
        if !company.isEmpty && !items.contains(where: { $0.name == company }) {
            company = ""
        }
    }

    // MARK: - السجل

    func loadHistory(api: ApiClient, quiet: Bool = false) async {
        if !quiet { historyState = .loading }
        do {
            history = try await api.history(limit: 200)
            historyState = .loaded
        } catch {
            if Task.isCancelled { return }
            let text = (error as? ApiError)?.message ?? "مش قادر أجيب السجل"
            historyState = .failed(text)
        }
    }

    // MARK: - الفاتورة

    func ticket(api: ApiClient, id: Int, force: Bool = false) async throws -> TicketDetail {
        if !force, let cached = details[id] { return cached }
        let fresh = try await api.ticket(id)
        details[id] = fresh
        return fresh
    }

    func invalidate(_ id: Int) {
        details.removeValue(forKey: id)
    }

    func remember(_ invoice: CreatedInvoice) {
        created[invoice.number] = invoice
    }

    func createdInvoice(_ number: Int) -> CreatedInvoice? {
        created[number]
    }
}
