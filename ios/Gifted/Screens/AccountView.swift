import SwiftUI

/// Your account: your name, language, sign-in and your data.
struct AccountView: View {
    @Environment(Account.self) private var account
    @Environment(GiftedStore.self) private var store
    @Environment(Router.self) private var router
    @Environment(CloudSync.self) private var sync
    @Environment(\.dismiss) private var dismiss

    @State private var language = LanguageSettings.shared
    @State private var confirmDelete = false
    @State private var isDeleting = false
    @State private var deleteProblem: String?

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
                        Text(account.firstName.map { L("Hi, \($0)", "Привет, \($0)") } ?? L("Your account", "Ваш аккаунт"))
                            .font(.giftedDisplay(20))
                            .foregroundStyle(Palette.espresso)
                    }
                    .padding(.vertical, 4)

                    TextField(L("Your name", "Ваше имя"), text: $account.displayName)
                        .textContentType(.name)
                        .autocorrectionDisabled()
                }

                Section {
                    Picker(L("Language", "Язык"), selection: Binding(get: { language.current }, set: { language.choose($0) })) {
                        Text("English").tag(AppLanguage.en)
                        Text("Русский").tag(AppLanguage.ru)
                    }
                    .pickerStyle(.segmented)
                } header: {
                    Text(L("Language", "Язык"))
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
}
