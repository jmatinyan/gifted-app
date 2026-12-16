import SwiftUI

struct RootView: View {
    @Environment(Router.self) private var router

    var body: some View {
        @Bindable var router = router

        tabContent
            .safeAreaInset(edge: .bottom, spacing: 0) {
                NavBar(selection: $router.tab) { tab in
                    // Tapping the open tab again goes back to its first screen.
                    switch tab {
                    case .gift: router.giftPath = NavigationPath()
                    case .saved: router.savedPath = NavigationPath()
                    case .people: router.peoplePath = NavigationPath()
                    case .nearby: router.nearbyQuery = nil
                    }
                }
            }
            .sheet(item: $router.printJob) { job in
                PrintingSheet(job: job)
            }
            .background(Palette.kraft.ignoresSafeArea())
            .preferredColorScheme(.light)
    }

    @ViewBuilder
    private var tabContent: some View {
        @Bindable var router = router

        switch router.tab {
        case .gift:
            NavigationStack(path: $router.giftPath) {
                HomeView()
                    .navigationDestination(for: GiftRoute.self) { route in
                        switch route {
                        case .ask(let personID, let occasion):
                            AskView(personID: personID, occasion: occasion)
                        case .receipt(let id):
                            ReceiptView(receiptID: id)
                        }
                    }
            }
        case .saved:
            NavigationStack(path: $router.savedPath) {
                SavedView()
                    .navigationDestination(for: UUID.self) { id in
                        ReceiptView(receiptID: id)
                    }
            }
        case .nearby:
            NearbyView()
        case .people:
            NavigationStack(path: $router.peoplePath) {
                PeopleView()
                    .navigationDestination(for: PeopleRoute.self) { route in
                        switch route {
                        case .person(let id): PersonView(personID: id)
                        case .receipt(let id): ReceiptView(receiptID: id)
                        }
                    }
            }
        }
    }
}
