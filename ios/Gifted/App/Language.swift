import SwiftUI
import Observation

/// The languages GIFTED can show. English is the default.
enum AppLanguage: String, CaseIterable {
    case en, ru

    /// What the language button shows.
    var badge: String {
        switch self {
        case .en: "EN"
        case .ru: "RU"
        }
    }

    var locale: Locale {
        switch self {
        case .en: Locale(identifier: "en_US")
        case .ru: Locale(identifier: "ru_RU")
        }
    }
}

/// Which language the app is in. Saved on the phone, so it stays after a restart.
/// Views that read it redraw when it changes.
@Observable
final class LanguageSettings {
    static let shared = LanguageSettings()

    private static let key = "gifted.language"

    private(set) var current: AppLanguage

    private init() {
        current = AppLanguage(rawValue: UserDefaults.standard.string(forKey: Self.key) ?? "") ?? .en
    }

    var isRussian: Bool { current == .ru }
    var locale: Locale { current.locale }

    func choose(_ language: AppLanguage) {
        current = language
        UserDefaults.standard.set(language.rawValue, forKey: Self.key)
    }

    func toggle() {
        choose(current == .en ? .ru : .en)
    }
}

/// Picks the English or the Russian wording, whichever the language button is set to.
func L(_ en: String, _ ru: String) -> String {
    LanguageSettings.shared.isRussian ? ru : en
}

/// Russian names for the fixed choices. The app keeps saving the English name,
/// so receipts, people and the server stay the same in both languages.
enum Words {
    static func show(_ english: String) -> String {
        guard LanguageSettings.shared.isRussian else { return english }
        return russian[english] ?? english
    }

    private static let russian: [String: String] = [
        // Who they are to you
        "Partner": "Партнёр",
        "Mother": "Мама",
        "Father": "Папа",
        "Mom": "Мама",
        "Dad": "Папа",
        "Grandparent": "Бабушка или дедушка",
        "Child": "Ребёнок",
        "Sibling": "Брат или сестра",
        "Best friend": "Лучший друг",
        "Friend": "Друг",
        "Coworker": "Коллега",
        "Other": "Другое",

        // Occasions
        "Just because": "Просто так",
        "Housewarming": "Новоселье",
        "First visit to their home": "Первый визит в гости",
        "Wedding": "Свадьба",
        "Engagement": "Помолвка",
        "Baby shower": "Бэби шауэр",
        "Anniversary": "Годовщина",
        "Graduation": "Выпускной",
        "New job": "Новая работа",
        "Thank you": "В знак благодарности",
        "Get well soon": "Выздоравливай",
        "Birthday": "День рождения",

        // Vibes
        "Cozy": "Уютный",
        "Trendy": "Модный",
        "Y2K": "Y2K",
        "Preppy": "Преппи",
        "Cheerful": "Весёлый",
        "Romantic": "Романтичный",
        "Funny": "Смешной",
        "Traditional": "Классический",
        "Minimal": "Минимализм",
        "Serious": "Серьёзный",
        "Professional": "Деловой",
        "Sentimental": "Трогательный",
        "Vintage": "Винтаж",
        "Artsy": "Творческий",
        "Luxe": "Люкс",
        "Outdoorsy": "Для природы",
        "Self-care": "Забота о себе",
        "Techy": "Техника",

        // Kinds of shops on the map
        "Gift shop": "Магазин подарков",
        "Florist": "Цветы",
        "Bookstore": "Книжный",
        "Candle shop": "Свечи",
        "Bakery": "Пекарня",
        "Plant nursery": "Растения",
    ]
}

/// Russian counting words, like 1 день, 2 дня, 5 дней.
enum Plural {
    static func ru(_ n: Int, one: String, few: String, many: String) -> String {
        let tens = n % 100
        let ones = n % 10
        if (11...14).contains(tens) { return many }
        if ones == 1 { return one }
        if (2...4).contains(ones) { return few }
        return many
    }
}

/// A small EN / RU button that switches the whole app's language.
struct LanguageButton: View {
    @State private var language = LanguageSettings.shared

    var body: some View {
        Button {
            withAnimation(.snappy) { language.toggle() }
        } label: {
            Text(language.current.badge)
                .font(.giftedMono(13, weight: .semibold))
                .foregroundStyle(Palette.espresso)
                .frame(width: 40, height: 40)
                .background(Palette.paper, in: Circle())
                .overlay(Circle().stroke(Palette.edge, lineWidth: 1))
                .frame(width: 44, height: 44)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(L("Language: English. Switch to Russian", "Язык: русский. Переключить на английский"))
    }
}
