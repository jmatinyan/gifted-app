import SwiftUI

/// Your account: your name, sign-in, the server the app talks to, and your data.
struct AccountView: View {
    @Environment(Account.self) private var account
    @Environment(GiftedStore.self) private var store
    @Environment(Router.self) private var router
    @Environment(CloudSync.self) private var sync
    @Environment(\.dismiss) private var dismiss

    @State private var server = ServerSettings.shared
    @State private var language = LanguageSettings.shared
    @State private var testState = TestState.idle
    @State private var confirmDelete = false
    @State private var isDeleting = false
    @State private var deleteProblem: String?

    private enum TestState: Equatable {
        case idle
        case testing
        case passed
        case failed(String)
    }

    var body: some View {
        @Bindable var account = account

        NavigationStack {
            Form {
                Section {
                    HStack(spacing: 14) {
                        Text(initials)
                            .font(.giftedDisplay(22))
                            .foregroundStyle(Palette.espresso)
                            .frame(width: 56, height: 56)
                            .background(Palette.pink.opacity(0.6), in: Circle())
                        VStack(alignment: .leading, spacing: 2) {
                            Text(account.firstName.map { L("Hi, \($0)", "Привет, \($0)") } ?? L("Your account", "Ваш аккаунт"))
                                .font(.giftedDisplay(20))
                            Text(statusLine)
                                .font(.giftedText(13))
                                .foregroundStyle(Palette.ink)
                        }
                        .foregroundStyle(Palette.espresso)
                    }
                    .padding(.vertical, 4)

                    TextField(L("Your name", "Ваше имя"), text: $account.displayName)
                        .textContentType(.name)
                        .autocorrectionDisabled()
                } footer: {
                    Text(L("GIFTED uses your name to greet you and to sign thank-you notes.", "GIFTED использует ваше имя, чтобы здороваться и подписывать открытки."))
                }

                Section {
                    Picker(L("Language", "Язык"), selection: Binding(get: { language.current }, set: { language.choose($0) })) {
                        Text("English").tag(AppLanguage.en)
                        Text("Русский").tag(AppLanguage.ru)
                    }
                } footer: {
                    Text(L("Gift ideas print in the language you pick here.", "Идеи подарков печатаются на выбранном здесь языке."))
                }

                Section {
                    if account.isSignedIn {
                        LabeledContent(L("Email", "Почта"), value: account.email ?? "")
                        Button {
                            Task { await sync.syncNow() }
                        } label: {
                            HStack {
                                Text(L("Sync now", "Синхронизировать"))
                                Spacer()
                                if sync.isSyncing { ProgressView().controlSize(.small) }
                            }
                        }
                        .disabled(sync.isSyncing)
                        Button(L("Sign out", "Выйти"), role: .destructive) { account.signOut() }
                    } else {
                        SignInPanel(
                            title: L("Keep your gifts safe", "Сохраните свои подарки"),
                            subtitle: L("Sign in so your people and receipts can follow you to a new phone.", "Войдите, чтобы люди и чеки перешли с вами на новый телефон.")
                        )
                        .listRowBackground(Color.clear)
                        .listRowInsets(EdgeInsets())
                    }
                } header: {
                    Text(L("Sign in", "Вход"))
                } footer: {
                    if account.isSignedIn {
                        if let problem = sync.problem {
                            Text(problem).foregroundStyle(Palette.deepPink)
                        } else if let lastSynced = sync.lastSynced {
                            let synced = lastSynced.formatted(.relative(presentation: .named).locale(language.locale))
                            Text(L("Last synced \(synced).", "Последняя синхронизация: \(synced)."))
                        } else {
                            Text(L("Your people and receipts sync to your account.", "Ваши люди и чеки синхронизируются с аккаунтом."))
                        }
                    }
                }

                Section {
                    LabeledContent(L("Address", "Адрес")) {
                        TextField("http://localhost:8787", text: $server.address)
                            .multilineTextAlignment(.trailing)
                            .keyboardType(.URL)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                    }
                    LabeledContent(L("Token", "Токен")) {
                        SecureField("APP_TOKEN", text: $server.token)
                            .multilineTextAlignment(.trailing)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                    }
                    Button {
                        Task { await testConnection() }
                    } label: {
                        HStack {
                            Text(L("Test connection", "Проверить связь"))
                            Spacer()
                            testBadge
                        }
                    }
                    .disabled(testState == .testing)
                    Button(L("Use the starting values", "Вернуть начальные значения")) {
                        server.resetToDefaults()
                        testState = .idle
                    }
                    .foregroundStyle(Palette.ink)
                } header: {
                    Text(L("Server", "Сервер"))
                } footer: {
                    switch testState {
                    case .failed(let message): Text(message).foregroundStyle(Palette.deepPink)
                    case .passed: Text(L("Connected. Printing will work.", "Связь есть. Печать будет работать."))
                    default:
                        Text(L("In the Simulator use http://localhost:8787. On your iPhone, use the address the server prints on your Mac, on the same Wi-Fi. The token must match APP_TOKEN in server/.env.", "В симуляторе используйте http://localhost:8787. На iPhone используйте адрес, который сервер показывает на Mac, в той же сети Wi-Fi. Токен должен совпадать с APP_TOKEN в server/.env."))
                    }
                }
                .onChange(of: server.address) { _, _ in testState = .idle }
                .onChange(of: server.token) { _, _ in testState = .idle }

                Section {
                    LabeledContent(L("People", "Люди"), value: "\(store.people.count)")
                    LabeledContent(L("Saved receipts", "Сохранённые чеки"), value: "\(store.savedReceipts.count)")
                    Button {
                        confirmDelete = true
                    } label: {
                        HStack {
                            Text(L("Delete all my data", "Удалить все мои данные"))
                            Spacer()
                            if isDeleting { ProgressView().controlSize(.small) }
                        }
                    }
                    .foregroundStyle(.red)
                    .disabled(isDeleting)
                } header: {
                    Text(L("Your data", "Ваши данные"))
                } footer: {
                    if let deleteProblem {
                        Text(deleteProblem).foregroundStyle(Palette.deepPink)
                    } else if account.isSignedIn {
                        Text(L("Kept on this phone and in your account, so it follows you to a new phone.", "Хранится на этом телефоне и в аккаунте, поэтому перейдёт с вами на новый телефон."))
                    } else {
                        Text(L("Kept on this phone only. Sign in to keep a copy in your account.", "Хранится только на этом телефоне. Войдите, чтобы сохранить копию в аккаунте."))
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .scrollDismissesKeyboard(.immediately)
            .background(Palette.kraft)
            .tint(Palette.espresso)
            .navigationTitle(L("Account", "Аккаунт"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(L("Done", "Готово")) { dismiss() }
                        .fontWeight(.semibold)
                }
            }
            .confirmationDialog(L("Delete all your data?", "Удалить все ваши данные?"), isPresented: $confirmDelete, titleVisibility: .visible) {
                Button(L("Delete everything", "Удалить всё"), role: .destructive) {
                    Task { await deleteEverything() }
                }
            } message: {
                Text(account.isSignedIn
                     ? L("This deletes your account and removes every person and receipt from this phone and from your account. It can't be undone.", "Это удалит ваш аккаунт и всех людей и чеки с этого телефона и из аккаунта. Отменить это нельзя.")
                     : L("This removes every person and receipt from this phone. It can't be undone.", "Это удалит всех людей и чеки с этого телефона. Отменить это нельзя."))
            }
        }
    }

    private var initials: String {
        let letters = (account.firstName ?? "").prefix(1)
        return letters.isEmpty ? "?" : letters.uppercased()
    }

    private var statusLine: String {
        account.isSignedIn ? L("Signed in. Your gifts are backed up.", "Вы вошли. Подарки сохранены в аккаунте.") : L("Not signed in. Your gifts stay on this phone.", "Вы не вошли. Подарки хранятся только на этом телефоне.")
    }

    /// Deletes the account first when signed in, so nothing is left behind
    /// in the cloud. Then clears this phone.
    private func deleteEverything() async {
        isDeleting = true
        deleteProblem = nil
        if account.isSignedIn {
            sync.cancelPending()
            do {
                try await account.deleteAccount()
            } catch {
                deleteProblem = (error as? LocalizedError)?.errorDescription
                    ?? L("Your account couldn't be deleted. Nothing was removed. Try again.", "Не получилось удалить аккаунт. Ничего не удалено. Попробуйте снова.")
                isDeleting = false
                return
            }
        }
        store.deleteEverything()
        account.forgetEverything()
        isDeleting = false
        router.backToGiftHome()
        dismiss()
    }

    @ViewBuilder
    private var testBadge: some View {
        switch testState {
        case .idle: EmptyView()
        case .testing: ProgressView().controlSize(.small)
        case .passed: Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
        case .failed: Image(systemName: "exclamationmark.circle.fill").foregroundStyle(Palette.deepPink)
        }
    }

    private func testConnection() async {
        testState = .testing
        do {
            try await GiftClient().ping()
            testState = .passed
        } catch {
            testState = .failed((error as? LocalizedError)?.errorDescription ?? L("That didn't work. Check the address.", "Не получилось. Проверьте адрес."))
        }
    }
}
