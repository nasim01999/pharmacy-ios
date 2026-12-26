import SwiftUI
import UIKit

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

    init() {
        // قوائم النظام (Menu) بتترسم باتجاه لغة الجهاز مش باتجاه التطبيق،
        // فبنفرض الاتجاه العربي على UIKit مرة واحدة من أول التشغيل.
        UIView.appearance().semanticContentAttribute = .forceRightToLeft
    }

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
    }
}

struct MainTabs: View {
    @EnvironmentObject var session: Session
    @StateObject private var router = Router()
    @StateObject private var store = InvoicesStore()
    @StateObject private var today = TodayStore()
    @State private var tab = 0

    var body: some View {
        TabView(selection: $tab) {
            NavigationStack {
                TodayView()
            }
            .tabItem {
                Label("اليوم", systemImage: "sun.max.fill")
            }
            .tag(0)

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

            NavigationStack {
                HistoryView()
            }
            .tabItem {
                Label("السجل", systemImage: "clock.arrow.circlepath")
            }
            .tag(2)
        }
        .tint(Theme.accent)
        .environmentObject(router)
        .environmentObject(store)
        .environmentObject(today)
    }
}
