import SwiftUI

@main
struct GiftedApp: App {
    @State private var store: GiftedStore
    @State private var account: Account
    @State private var sync: CloudSync
    @State private var router = Router()
    @State private var language = LanguageSettings.shared

    init() {
        let store = GiftedStore()
        let account = Account()
        _store = State(initialValue: store)
        _account = State(initialValue: account)
        _sync = State(initialValue: CloudSync(account: account, store: store))
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(store)
                .environment(account)
                .environment(sync)
                .environment(router)
                .tint(Palette.espresso)
                .environment(\.locale, language.locale)
        }
    }
}
