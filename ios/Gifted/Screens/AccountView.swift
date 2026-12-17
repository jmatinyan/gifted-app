import SwiftUI

/// Your account: your name, sign-in, the server the app talks to, and your data.
struct AccountView: View {
    @Environment(Account.self) private var account
    @Environment(GiftedStore.self) private var store
    @Environment(Router.self) private var router
    @Environment(CloudSync.self) private var sync
    @Environment(\.dismiss) private var dismiss

    @State private var server = ServerSettings.shared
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
                            Text(account.firstName.map { "Hi, \($0)" } ?? "Your account")
                                .font(.giftedDisplay(20))
                            Text(statusLine)
                                .font(.giftedText(13))
                                .foregroundStyle(Palette.ink)
                        }
                        .foregroundStyle(Palette.espresso)
                    }
                    .padding(.vertical, 4)

                    TextField("Your name", text: $account.displayName)
                        .textContentType(.name)
                        .autocorrectionDisabled()
                } footer: {
                    Text("GIFTED uses your name to greet you and to sign thank-you notes.")
                }

                Section {
                    if account.isSignedIn {
                        LabeledContent("Email", value: account.email ?? "")
                        Button {
                            Task { await sync.syncNow() }
                        } label: {
                            HStack {
                                Text("Sync now")
                                Spacer()
                                if sync.isSyncing { ProgressView().controlSize(.small) }
                            }
                        }
                        .disabled(sync.isSyncing)
                        Button("Sign out", role: .destructive) { account.signOut() }
                    } else {
                        SignInPanel(
                            title: "Keep your gifts safe",
                            subtitle: "Sign in so your people and receipts can follow you to a new phone."
                        )
                        .listRowBackground(Color.clear)
                        .listRowInsets(EdgeInsets())
                    }
                } header: {
                    Text("Sign in")
                } footer: {
                    if account.isSignedIn {
                        if let problem = sync.problem {
                            Text(problem).foregroundStyle(Palette.deepPink)
                        } else if let lastSynced = sync.lastSynced {
                            Text("Last synced \(lastSynced.formatted(.relative(presentation: .named))).")
                        } else {
                            Text("Your people and receipts sync to your account.")
                        }
                    }
                }

                Section {
                    LabeledContent("Address") {
                        TextField("http://localhost:8787", text: $server.address)
                            .multilineTextAlignment(.trailing)
                            .keyboardType(.URL)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                    }
                    LabeledContent("Token") {
                        SecureField("APP_TOKEN", text: $server.token)
                            .multilineTextAlignment(.trailing)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                    }
                    Button {
                        Task { await testConnection() }
                    } label: {
                        HStack {
                            Text("Test connection")
                            Spacer()
                            testBadge
                        }
                    }
                    .disabled(testState == .testing)
                    Button("Use the starting values") {
                        server.resetToDefaults()
                        testState = .idle
                    }
                    .foregroundStyle(Palette.ink)
                } header: {
                    Text("Server")
                } footer: {
                    switch testState {
                    case .failed(let message): Text(message).foregroundStyle(Palette.deepPink)
                    case .passed: Text("Connected. Printing will work.")
                    default:
                        Text("In the Simulator use http://localhost:8787. On your iPhone, use the address the server prints on your Mac, on the same Wi-Fi. The token must match APP_TOKEN in server/.env.")
                    }
                }
                .onChange(of: server.address) { _, _ in testState = .idle }
                .onChange(of: server.token) { _, _ in testState = .idle }

                Section {
                    LabeledContent("People", value: "\(store.people.count)")
                    LabeledContent("Saved receipts", value: "\(store.savedReceipts.count)")
                    Button {
                        confirmDelete = true
                    } label: {
                        HStack {
                            Text("Delete all my data")
                            Spacer()
                            if isDeleting { ProgressView().controlSize(.small) }
                        }
                    }
                    .foregroundStyle(.red)
                    .disabled(isDeleting)
                } header: {
                    Text("Your data")
                } footer: {
                    if let deleteProblem {
                        Text(deleteProblem).foregroundStyle(Palette.deepPink)
                    } else if account.isSignedIn {
                        Text("Kept on this phone and in your account, so it follows you to a new phone.")
                    } else {
                        Text("Kept on this phone only. Sign in to keep a copy in your account.")
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .scrollDismissesKeyboard(.immediately)
            .background(Palette.kraft)
            .tint(Palette.espresso)
            .navigationTitle("Account")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                        .fontWeight(.semibold)
                }
            }
            .confirmationDialog("Delete all your data?", isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("Delete everything", role: .destructive) {
                    Task { await deleteEverything() }
                }
            } message: {
                Text(account.isSignedIn
                     ? "This deletes your account and removes every person and receipt from this phone and from your account. It can't be undone."
                     : "This removes every person and receipt from this phone. It can't be undone.")
            }
        }
    }

    private var initials: String {
        let letters = (account.firstName ?? "").prefix(1)
        return letters.isEmpty ? "?" : letters.uppercased()
    }

    private var statusLine: String {
        account.isSignedIn ? "Signed in. Your gifts are backed up." : "Not signed in. Your gifts stay on this phone."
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
                    ?? "Your account couldn't be deleted. Nothing was removed. Try again."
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
            testState = .failed((error as? LocalizedError)?.errorDescription ?? "That didn't work. Check the address.")
        }
    }
}
