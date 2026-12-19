import Foundation

/// Someone the user buys gifts for.
struct Person: Identifiable, Codable, Hashable {
    var id = UUID()
    var name: String
    var relationship: String?
    var age: Int?
    /// The occasion to remember them by, like "Anniversary".
    var occasion: String?
    var date: Date?
    var repeatsYearly = true
    var notes = ""

    var firstName: String {
        name.split(separator: " ").first.map(String.init) ?? name
    }

    var initials: String {
        let parts = name.split(separator: " ").prefix(2)
        let letters = parts.compactMap(\.first).map(String.init).joined()
        return letters.isEmpty ? "?" : letters.uppercased()
    }

    /// The next time the date comes around, today included.
    func nextDate(from now: Date = .now, calendar: Calendar = .current) -> Date? {
        guard let date else { return nil }
        let today = calendar.startOfDay(for: now)
        guard repeatsYearly else { return date >= today ? date : nil }
        let parts = calendar.dateComponents([.month, .day], from: date)
        return calendar.nextDate(
            after: today.addingTimeInterval(-1),
            matching: parts,
            matchingPolicy: .nextTimePreservingSmallerComponents
        )
    }

    func daysUntil(from now: Date = .now, calendar: Calendar = .current) -> Int? {
        guard let next = nextDate(from: now, calendar: calendar) else { return nil }
        return calendar.dateComponents([.day], from: calendar.startOfDay(for: now), to: next).day
    }
}

/// What the app sends to the server. Empty optional fields are left out of the JSON.
struct GiftRequest: Codable, Hashable {
    var name: String
    var relationship: String?
    var age: Int?
    var occasion: String
    var occasionDate: String?
    var vibes: [String] = []
    var budgetMax: Int
    var details: String?
    var avoid: [String] = []
    /// "en" or "ru". Set when the request is sent, so the picks come back in the app's language.
    var language: String?
}

/// One line on the receipt.
struct GiftPick: Codable, Hashable, Identifiable {
    var id = UUID()
    var title: String
    var why: String
    var priceLow: Int
    var priceHigh: Int
    var category: String
    var whereToLook: String
    var searchQuery: String

    enum CodingKeys: String, CodingKey {
        case id, title, why, priceLow, priceHigh, category, whereToLook, searchQuery
    }

    init(title: String, why: String, priceLow: Int, priceHigh: Int, category: String, whereToLook: String, searchQuery: String) {
        self.title = title
        self.why = why
        self.priceLow = priceLow
        self.priceHigh = priceHigh
        self.category = category
        self.whereToLook = whereToLook
        self.searchQuery = searchQuery
    }

    /// Forgiving on purpose: the server sends no id, and a missing field shouldn't lose the whole receipt.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = (try? c.decode(UUID.self, forKey: .id)) ?? UUID()
        title = (try? c.decode(String.self, forKey: .title)) ?? "A gift idea"
        why = (try? c.decode(String.self, forKey: .why)) ?? ""
        priceLow = Self.number(c, .priceLow)
        priceHigh = max(Self.number(c, .priceHigh), priceLow)
        category = (try? c.decode(String.self, forKey: .category)) ?? "Gift"
        whereToLook = (try? c.decode(String.self, forKey: .whereToLook)) ?? ""
        searchQuery = (try? c.decode(String.self, forKey: .searchQuery)) ?? "gift shop"
    }

    private static func number(_ c: KeyedDecodingContainer<CodingKeys>, _ key: CodingKeys) -> Int {
        if let i = try? c.decode(Int.self, forKey: key) { return i }
        if let d = try? c.decode(Double.self, forKey: key) { return Int(d.rounded()) }
        return 0
    }
}

struct GiftPicksResponse: Codable {
    var picks: [GiftPick]
    var thankYou: String
}

/// A printed set of five picks.
struct Receipt: Identifiable, Codable, Hashable {
    var id = UUID()
    var number: Int
    var personID: UUID?
    var request: GiftRequest
    var picks: [GiftPick]
    var thankYou: String
    var createdAt = Date.now
    var isSaved = false

    var lowTotal: Int { picks.map(\.priceLow).min() ?? 0 }
    var highTotal: Int { picks.map(\.priceHigh).max() ?? 0 }
}

/// The choices on the Ask screen, in the order the mockup shows them.
enum GiftOptions {
    /// Close family first, then friends and work.
    static let relationships = ["Partner", "Mother", "Father", "Sibling", "Child", "Grandparent", "Best friend", "Friend", "Coworker", "Other"]

    /// The most common occasions. Anything else goes under Other.
    static let occasions = [
        "Just because", "Thank you", "Get well soon", "Housewarming", "Engagement",
        "Wedding", "Anniversary", "Baby shower", "Graduation", "New job", "Other",
    ]

    /// Grouped by feel: warm and fun, then classic, then polished, then interests.
    static let vibes = [
        "Cozy", "Sentimental", "Romantic", "Cheerful", "Funny", "Trendy", "Y2K",
        "Traditional", "Vintage", "Minimal", "Preppy",
        "Luxe", "Professional", "Serious",
        "Artsy", "Techy", "Outdoorsy", "Self-care",
    ]

    /// Older saves used Mom and Dad. They read as Mother and Father now.
    static func currentRelationship(_ saved: String?) -> String? {
        switch saved {
        case "Mom": "Mother"
        case "Dad": "Father"
        default: saved
        }
    }

    static let maxVibes = 3
    static let budgetRange = 10.0...1000.0
    static let budgetStep = 5.0
    static let defaultBudget = 75

    /// Shop types for the Nearby screen's quick filters.
    static let nearbyCategories = ["Gift shop", "Florist", "Bookstore", "Candle shop", "Bakery", "Plant nursery"]
}
