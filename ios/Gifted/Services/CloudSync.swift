import Foundation
import Observation

/// Keeps your people and receipts in your GIFTED account while you're signed in.
/// The phone keeps its own copy too, so the app works without internet.
@Observable
final class CloudSync {
    private(set) var isSyncing = false
    private(set) var lastSynced: Date?
    private(set) var problem: String?

    @ObservationIgnored private let account: Account
    @ObservationIgnored private let store: GiftedStore
    @ObservationIgnored private let client = SupabaseClient()
    @ObservationIgnored private var pendingPush: Task<Void, Never>?
    @ObservationIgnored private var applyingAccount = false
    /// The account this phone has already pulled from. Nothing goes up before
    /// that, so a new phone can't erase what's in the account.
    @ObservationIgnored private var pulledFor: String?

    init(account: Account, store: GiftedStore) {
        self.account = account
        self.store = store
        store.didSave = { [weak self] in self?.schedulePush() }
    }

    /// Brings in what's in your account, then sends up what only this phone has.
    /// Runs when the app opens and right after you sign in.
    func syncNow() async {
        guard account.isSignedIn else { return }
        isSyncing = true
        defer { isSyncing = false }
        do {
            let token = try await account.accessToken()
            let people: [Person] = try await client.fetch("people", token: token)
            let receipts: [Receipt] = try await client.fetch("receipts", token: token)
            applyingAccount = true
            store.merge(people: people, receipts: receipts)
            applyingAccount = false
            pulledFor = account.session?.userID
            try await pushAll()
        } catch is CancellationError {
            applyingAccount = false
        } catch {
            applyingAccount = false
            problem = (error as? LocalizedError)?.errorDescription ?? L("Syncing didn't finish.", "Синхронизация не завершилась.")
        }
    }

    /// Waits a moment after a change, so a burst of edits goes up together.
    private func schedulePush() {
        guard account.isSignedIn, !applyingAccount,
              pulledFor != nil, pulledFor == account.session?.userID else { return }
        pendingPush?.cancel()
        pendingPush = Task { [weak self] in
            try? await Task.sleep(for: .seconds(1))
            guard !Task.isCancelled, let self else { return }
            do {
                try await self.pushAll()
            } catch is CancellationError {
            } catch {
                self.problem = (error as? LocalizedError)?.errorDescription ?? L("Syncing didn't finish.", "Синхронизация не завершилась.")
            }
        }
    }

    /// Stops any upload that's waiting. Used before deleting the account.
    func cancelPending() {
        pendingPush?.cancel()
        pendingPush = nil
        pulledFor = nil
    }

    /// Makes your account match this phone: adds and updates everything here,
    /// and removes what you deleted.
    private func pushAll() async throws {
        let token = try await account.accessToken()
        guard let userID = account.session?.userID, userID == pulledFor else { throw SupabaseError.signedOut }
        try await client.upsert("people", store.people, token: token)
        try await client.upsert("receipts", store.receipts, token: token)
        try await client.deleteMissing("people", keeping: store.people.map(\.id), userID: userID, token: token)
        try await client.deleteMissing("receipts", keeping: store.receipts.map(\.id), userID: userID, token: token)
        lastSynced = .now
        problem = nil
    }
}
