import Foundation
import Observation

/// Everything the app keeps on the phone: people, receipts and a few settings.
/// Saved as one JSON file in Application Support.
@Observable
final class GiftedStore {
    private(set) var people: [Person] = []
    private(set) var receipts: [Receipt] = []
    private(set) var nextReceiptNumber = 1
    private(set) var hasOnboarded = false

    private struct Snapshot: Codable {
        var people: [Person]
        var receipts: [Receipt]
        var nextReceiptNumber: Int
        var hasOnboarded: Bool
    }

    private let fileURL: URL

    /// Called after every save, so CloudSync can send the change to your account.
    @ObservationIgnored var didSave: (() -> Void)?

    init(fileURL: URL? = nil) {
        if let fileURL {
            self.fileURL = fileURL
        } else {
            let folder = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            self.fileURL = folder.appendingPathComponent("gifted.json")
        }
        load()
    }

    // MARK: Reading

    func person(_ id: UUID?) -> Person? {
        guard let id else { return nil }
        return people.first { $0.id == id }
    }

    func receipt(_ id: UUID) -> Receipt? {
        receipts.first { $0.id == id }
    }

    var savedReceipts: [Receipt] {
        receipts.filter(\.isSaved).sorted { $0.createdAt > $1.createdAt }
    }

    func receipts(for person: Person) -> [Receipt] {
        savedReceipts.filter { $0.personID == person.id }
    }

    /// People with a date coming up, soonest first.
    func upcoming(limit: Int = .max) -> [(person: Person, days: Int)] {
        people
            .compactMap { p in p.daysUntil().map { (p, $0) } }
            .sorted { $0.1 < $1.1 }
            .prefix(limit)
            .map { (person: $0.0, days: $0.1) }
    }

    // MARK: Changing

    func finishOnboarding() {
        hasOnboarded = true
        save()
    }

    @discardableResult
    func makeReceipt(request: GiftRequest, response: GiftPicksResponse, personID: UUID?) -> Receipt {
        let receipt = Receipt(
            number: nextReceiptNumber,
            personID: personID,
            request: request,
            picks: response.picks,
            thankYou: response.thankYou
        )
        nextReceiptNumber += 1
        receipts.append(receipt)
        // Unsaved receipts are only kept until the next few prints.
        let unsaved = receipts.filter { !$0.isSaved }
        if unsaved.count > 10 {
            let drop = Set(unsaved.prefix(unsaved.count - 10).map(\.id))
            receipts.removeAll { drop.contains($0.id) }
        }
        save()
        return receipt
    }

    /// Saves a receipt to the person's page, adding the person if they're new.
    func saveReceipt(_ id: UUID) {
        guard let index = receipts.firstIndex(where: { $0.id == id }) else { return }
        var receipt = receipts[index]
        if receipt.personID == nil || person(receipt.personID) == nil {
            let name = receipt.request.name.trimmingCharacters(in: .whitespaces)
            if let existing = people.first(where: { $0.name.caseInsensitiveCompare(name) == .orderedSame }) {
                receipt.personID = existing.id
            } else {
                let newPerson = Person(
                    name: name,
                    relationship: receipt.request.relationship,
                    age: receipt.request.age,
                    occasion: receipt.request.occasion
                )
                people.append(newPerson)
                receipt.personID = newPerson.id
            }
        }
        receipt.isSaved = true
        receipts[index] = receipt
        save()
    }

    func unsaveReceipt(_ id: UUID) {
        guard let index = receipts.firstIndex(where: { $0.id == id }) else { return }
        receipts[index].isSaved = false
        save()
    }

    func upsertPerson(_ person: Person) {
        if let index = people.firstIndex(where: { $0.id == person.id }) {
            people[index] = person
        } else {
            people.append(person)
        }
        people.sort { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        save()
    }

    func deletePerson(_ id: UUID) {
        people.removeAll { $0.id == id }
        for i in receipts.indices where receipts[i].personID == id {
            receipts[i].personID = nil
        }
        save()
    }

    func deleteReceipt(_ id: UUID) {
        receipts.removeAll { $0.id == id }
        save()
    }

    /// Adds people picked from Contacts, skipping names that are already here.
    /// Returns how many were added.
    @discardableResult
    func addPeople(_ newPeople: [Person]) -> Int {
        var added = 0
        for person in newPeople {
            let name = person.name.trimmingCharacters(in: .whitespaces)
            guard !name.isEmpty,
                  !people.contains(where: { $0.name.caseInsensitiveCompare(name) == .orderedSame })
            else { continue }
            people.append(person)
            added += 1
        }
        people.sort { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        save()
        return added
    }

    /// Adds people and receipts from your account that this phone doesn't have yet.
    /// When both have the same one, this phone's copy wins, since it's the newest.
    func merge(people remotePeople: [Person], receipts remoteReceipts: [Receipt]) {
        let localPeople = Set(people.map(\.id))
        let localReceipts = Set(receipts.map(\.id))
        people += remotePeople.filter { !localPeople.contains($0.id) }.map(Self.updated)
        receipts += remoteReceipts.filter { !localReceipts.contains($0.id) }
        people.sort { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        nextReceiptNumber = max(nextReceiptNumber, (receipts.map(\.number).max() ?? 0) + 1)
        if !people.isEmpty || !receipts.isEmpty { hasOnboarded = true }
        save()
    }

    /// Removes every person and receipt and shows the welcome page again.
    func deleteEverything() {
        people = []
        receipts = []
        nextReceiptNumber = 1
        hasOnboarded = false
        save()
    }

    /// Brings an older saved person up to today's choices, like Mom becoming Mother.
    private static func updated(_ person: Person) -> Person {
        var person = person
        person.relationship = GiftOptions.currentRelationship(person.relationship)
        return person
    }

    // MARK: Disk

    private func load() {
        guard let data = try? Data(contentsOf: fileURL),
              let snap = try? JSONDecoder().decode(Snapshot.self, from: data) else { return }
        people = snap.people.map(Self.updated)
        receipts = snap.receipts
        nextReceiptNumber = max(snap.nextReceiptNumber, (snap.receipts.map(\.number).max() ?? 0) + 1)
        hasOnboarded = snap.hasOnboarded
    }

    private func save() {
        let snap = Snapshot(people: people, receipts: receipts, nextReceiptNumber: nextReceiptNumber, hasOnboarded: hasOnboarded)
        do {
            let data = try JSONEncoder().encode(snap)
            try data.write(to: fileURL, options: [.atomic, .completeFileProtection])
        } catch {
            print("GIFTED couldn't save: \(error)")
        }
        didSave?()
    }
}
