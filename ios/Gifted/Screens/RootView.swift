import SwiftUI

struct RootView: View {
    @Environment(Router.self) private var router
    @Environment(GiftedStore.self) private var store
    @Environment(Account.self) private var account
    @Environment(CloudSync.self) private var sync
    @State private var keyboard = KeyboardObserver()
    /// Tabs you've opened at least once. They stay built, so going back to one
    /// (the map most of all) doesn't build it again from scratch.
    @State private var opened: Set<AppTab> = []

    /// The welcome page has no nav bar, and the bar steps aside while you type
    /// so it never sits on top of the keyboard or the box you're typing in.
    private var showsNavBar: Bool { store.hasOnboarded && !keyboard.isVisible && !router.isAsking }

    var body: some View {
        @Bindable var router = router
        @Bindable var account = account

        // The screens sit above the bar instead of under it, so nothing can hide behind it.
        VStack(spacing: 0) {
            tabContent
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            if showsNavBar {
                navBar
            }
        }
        .sheet(item: $router.printJob) { job in
            PrintingSheet(job: job)
        }
        .background(Palette.kraft.ignoresSafeArea())
        .preferredColorScheme(.light)
        .dismissesKeyboardOnTap()
        // Syncs when the app opens and again whenever someone signs in.
        .task(id: account.session?.userID) { await sync.syncNow() }
        // Links in GIFTED's emails (welcome, sign-in, password reset) open here.
        .onOpenURL { url in
            Task { await account.handle(url) }
        }
        .sheet(isPresented: $account.needsNewPassword) {
            NewPasswordSheet()
                .environment(account)
        }
        .alert(
            L("That email link didn't work", "Ссылка из письма не сработала"),
            isPresented: Binding(
                get: { account.linkProblem != nil },
                set: { if !$0 { account.linkProblem = nil } }
            )
        ) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(account.linkProblem ?? "")
        }
    }

    private var navBar: some View {
        @Bindable var router = router

        return NavBar(selection: $router.tab) { tab in
            // Tapping the open tab again goes back to its first screen.
            switch tab {
            case .gift: router.giftPath = NavigationPath()
            case .saved: router.savedPath = NavigationPath()
            case .people: router.peoplePath = NavigationPath()
            case .nearby: router.nearbyQuery = nil
            }
        }
    }

    private var tabContent: some View {
        ZStack {
            ForEach(AppTab.allCases, id: \.self) { tab in
                let isOn = tab == router.tab
                if isOn || opened.contains(tab) {
                    screen(for: tab)
                        .opacity(isOn ? 1 : 0)
                        .allowsHitTesting(isOn)
                        .accessibilityHidden(!isOn)
                        .environment(\.isActiveTab, isOn)
                }
            }
        }
        .onChange(of: router.tab, initial: true) { _, tab in
            opened.insert(tab)
        }
    }

    @ViewBuilder
    private func screen(for tab: AppTab) -> some View {
        @Bindable var router = router

        switch tab {
        case .gift:
            NavigationStack(path: $router.giftPath) {
                HomeView()
                    .navigationDestination(for: GiftRoute.self) { route in
                        switch route {
                        case .ask(let personID, let occasion):
                            AskView(personID: personID, occasion: occasion)
                        case .receipt(let id):
                            ReceiptView(receiptID: id, onClose: router.backToGiftHome)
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
