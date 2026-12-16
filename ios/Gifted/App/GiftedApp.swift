import SwiftUI

@main
struct GiftedApp: App {
    @State private var store = GiftedStore()
    @State private var account = Account()
    @State private var router = Router()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(store)
                .environment(account)
                .environment(router)
                .tint(Palette.espresso)
        }
    }
}
