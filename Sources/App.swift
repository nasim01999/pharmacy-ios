import SwiftUI

enum Route: Hashable {
    case ticket(Int)
    case edit(Int)
    case done(Int)
    case invoice(Int)      // فاتورة من شاشة اليوم (من نتيجة التحويل الجماعي)
}

final class Router: ObservableObject {
    @Published var path: [Route] = []

    func toList() {
        path.removeAll()
    }
}

@main
struct PharmacyMobileApp: App {
    @StateObject private var session = Session()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(session)
                .environment(\.layoutDirection, .rightToLeft)
                .preferredColorScheme(.light)
        }
    }
}

struct RootView: View {
    @EnvironmentObject var session: Session
    @Environment(\.scenePhase) private var scenePhase

    /// بيتغيّر لما التطبيق يروح أو يرجع، أو لما الاتصال يقوم، فالنبضة بتبدأ من أول وجديد
    private var heartbeatKey: String {
        "\(scenePhase == .active)-\(session.connected)"
    }

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            if session.connected {
                MainTabs()
            } else {
                ConnectView()
            }
        }
        .task {
            await session.bootstrap()
        }
        // نبضة كل ٢٥ ثانية طول ما التطبيق في المقدمة، وأول ما يرجع لها
        .task(id: heartbeatKey) {
            guard session.connected, scenePhase == .active else { return }
            while !Task.isCancelled {
                await session.beat()
                try? await Task.sleep(nanoseconds: 25_000_000_000)
            }
        }
        .onChange(of: scenePhase) { phase in
            // رجع للتطبيق: نحدّث أصناف الاقتراحات (لو عدّى وقت كفاية)
            if phase == .active {
                Task { await session.loadItems() }
                // الصلاحيات ممكن تتغيّر من الكمبيوتر وانت برّه التطبيق
                Task { await session.refreshAllow() }
            }
        }
    }
}

struct MainTabs: View {
    @EnvironmentObject var session: Session
    @StateObject private var router = Router()
    @StateObject private var store = InvoicesStore()
    @StateObject private var today = TodayStore()
    @State private var tab = 0

    /// أول تاب مسموح، عشان لو «اليوم» مقفول يفتح على اللي بعده
    private var firstAllowedTab: Int {
        if session.allow.today { return 0 }
        if session.allow.invoices { return 1 }
        return 2
    }

    private func allowed(_ tag: Int) -> Bool {
        switch tag {
        case 0: return session.allow.today
        case 1: return session.allow.invoices
        default: return true
        }
    }

    var body: some View {
        TabView(selection: $tab) {
            if session.allow.today {
                NavigationStack {
                    TodayView(isActive: tab == 0)
                }
                .tabItem {
                    Label("اليوم", systemImage: "sun.max.fill")
                }
                .tag(0)
            }

            if session.allow.invoices {
            NavigationStack(path: $router.path) {
                MemosView()
                    .navigationDestination(for: Route.self) { route in
                        switch route {
                        case .ticket(let id):
                            TicketView(ticketID: id)
                        case .edit(let id):
                            GeneralEditView(ticketID: id)
                        case .done(let number):
                            DoneView(number: number)
                        case .invoice(let number):
                            TodayInvoiceView(number: number)
                        }
                    }
            }
            .tabItem {
                Label("الفواتير", systemImage: "doc.text.magnifyingglass")
            }
            .tag(1)
            }

            NavigationStack {
                HistoryView()
            }
            .tabItem {
                Label("السجل", systemImage: "clock.arrow.circlepath")
            }
            .tag(2)
        }
        .tint(Theme.accent)
        .onAppear {
            if !allowed(tab) { tab = firstAllowedTab }
        }
        .onChange(of: session.allow) { _ in
            if !allowed(tab) { tab = firstAllowedTab }
        }
        .environmentObject(router)
        .environmentObject(store)
        .environmentObject(today)
    }
}
