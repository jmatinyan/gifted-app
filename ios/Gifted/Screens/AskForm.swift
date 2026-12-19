import Foundation
import Observation

/// What the user has filled in on the Ask screen.
/// Each part of the screen reads only the fields it shows, so typing in one box
/// doesn't redraw the whole form. That keeps the keyboard quick.
@Observable
final class AskForm {
    var name = ""
    var relationship: String?
    var age = 30.0
    var ageSet = false
    var occasion: String?
    var otherOccasion = ""
    var hasDate = false
    var date = Date.now
    var vibes: [String] = []
    var budget = Double(GiftOptions.defaultBudget)
    var details = ""

    init(occasion: String? = nil) {
        if let occasion { use(occasion) }
    }

    /// Picks a saved occasion. One that isn't in the list, like an old "Birthday", goes under Other.
    private func use(_ saved: String) {
        if GiftOptions.occasions.contains(saved) {
            occasion = saved
        } else {
            occasion = "Other"
            otherOccasion = saved
        }
    }

    var trimmedName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }

    var occasionText: String? {
        guard let occasion else { return nil }
        if occasion == "Other" {
            let typed = otherOccasion.trimmingCharacters(in: .whitespacesAndNewlines)
            return typed.isEmpty ? nil : typed
        }
        return occasion
    }

    var canPrint: Bool { !trimmedName.isEmpty && occasionText != nil }

    /// Up to three vibes. Picking a fourth keeps the newest three.
    func toggleVibe(_ option: String) {
        if let i = vibes.firstIndex(of: option) {
            vibes.remove(at: i)
        } else {
            vibes.append(option)
            if vibes.count > GiftOptions.maxVibes { vibes.removeFirst() }
        }
    }

    /// Fills in what we already know about a saved person.
    func prefill(from person: Person) {
        guard name.isEmpty else { return }
        name = person.name
        relationship = GiftOptions.currentRelationship(person.relationship)
        if let personAge = person.age {
            age = Double(personAge)
            ageSet = true
        }
        if occasion == nil, let saved = person.occasion { use(saved) }
        if let next = person.nextDate() {
            hasDate = true
            date = next
        }
        if details.isEmpty { details = person.notes }
    }

    func makeRequest() -> GiftRequest? {
        guard let occasionText, !trimmedName.isEmpty else { return nil }
        let trimmedDetails = details.trimmingCharacters(in: .whitespacesAndNewlines)
        return GiftRequest(
            name: trimmedName,
            relationship: relationship,
            age: ageSet ? Int(age) : nil,
            occasion: occasionText,
            occasionDate: hasDate ? date.formatted(.dateTime.month(.wide).day().year().locale(Locale(identifier: "en_US"))) : nil,
            vibes: vibes,
            budgetMax: Int(budget),
            details: trimmedDetails.isEmpty ? nil : trimmedDetails
        )
    }
}
