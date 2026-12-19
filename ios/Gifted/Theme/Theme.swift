import SwiftUI
import UIKit

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: opacity
        )
    }
}

/// The gift receipt palette: kraft paper, browns and one dusty pink.
enum Palette {
    static let kraft = Color(hex: 0xF4EDE2)
    static let paper = Color(hex: 0xFFFCF6)
    static let oat = Color(hex: 0xE8DCC9)
    static let espresso = Color(hex: 0x3A2A1F)
    static let ink = Color(hex: 0x4E3828)
    static let twine = Color(hex: 0xD8C7AF)
    static let stitch = Color(hex: 0xCDBA9F)
    static let edge = Color(hex: 0xB9A284)
    static let muted = Color(hex: 0xA8957C)
    static let pink = Color(hex: 0xD7A29E)
    static let deepPink = Color(hex: 0x9E5F5B)

    /// Section swatches from the Ask screen.
    static let swatchWho = Color(hex: 0xD7A29E)
    static let swatchRelationship = Color(hex: 0xA9B59A)
    static let swatchAge = Color(hex: 0xD9B45A)
    static let swatchOccasion = Color(hex: 0xC98A6B)
    static let swatchVibe = Color(hex: 0x8FA3B5)
    static let swatchBudget = Color(hex: 0xB69AB0)
    static let swatchDetails = Color(hex: 0xC4A27F)

    static let avatarColors: [Color] = [swatchWho, swatchRelationship, swatchAge, swatchVibe, swatchBudget, swatchOccasion]
}

/// Serif for headings (the mockup uses Fraunces), mono for receipt lines (IBM Plex Mono),
/// and the system face for body text (Work Sans). The system versions stand in until the
/// real fonts are bundled.
extension Font {
    /// Headings grow less with the phone's text size, so big titles stay tidy.
    static func giftedDisplay(_ size: CGFloat, weight: Font.Weight = .semibold) -> Font {
        .system(size: scaled(size, cap: size >= 20 ? 1.15 : 1.35), weight: weight, design: .serif)
    }

    static func giftedMono(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        .system(size: scaled(size), weight: weight, design: .monospaced)
    }

    static func giftedText(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        .system(size: scaled(size), weight: weight)
    }

    /// Grows text with the phone's text size setting, up to a third bigger,
    /// so screens stay readable without pushing buttons off small phones.
    private static func scaled(_ size: CGFloat, cap: CGFloat = 1.35) -> CGFloat {
        min(UIFontMetrics.default.scaledValue(for: size), size * cap)
    }
}

enum Fmt {
    static func money(_ n: Int) -> String { "$" + n.formatted(.number.locale(Locale(identifier: "en_US"))) }

    static func priceRange(_ low: Int, _ high: Int) -> String {
        low == high ? money(low) : "\(money(low))–\(money(high))"
    }

    static func budget(_ n: Int) -> String {
        n >= 1000 ? "$1,000+" : L("Up to \(money(n))", "До \(money(n))")
    }

    static func age(_ a: Int) -> String {
        switch a {
        case 0: L("Under 1", "Меньше года")
        case 100...: "100+"
        default: L("\(a) years old", "\(a) \(Plural.ru(a, one: "год", few: "года", many: "лет"))")
        }
    }

    static func receiptNumber(_ n: Int) -> String { String(format: "%04d", n) }

    static func dayAndDate(_ d: Date) -> String {
        d.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day().locale(LanguageSettings.shared.locale))
    }

    static func monthDay(_ d: Date) -> String {
        d.formatted(.dateTime.month(.abbreviated).day().locale(LanguageSettings.shared.locale))
    }

    static func monthYear(_ d: Date) -> String {
        d.formatted(.dateTime.month(.wide).year().locale(LanguageSettings.shared.locale))
    }

    static func days(_ n: Int) -> String {
        switch n {
        case 0: L("Today", "Сегодня")
        case 1: L("Tomorrow", "Завтра")
        default: L("\(n) days", "\(n) \(Plural.ru(n, one: "день", few: "дня", many: "дней"))")
        }
    }
}
