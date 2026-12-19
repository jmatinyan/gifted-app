import SwiftUI
import Observation

enum AppTab: Hashable, CaseIterable {
    case gift, saved, nearby, people

    var title: String {
        switch self {
        case .gift: L("Gift", "Подарок")
        case .saved: L("Saved", "Сохранено")
        case .nearby: L("Nearby", "Рядом")
        case .people: L("People", "Люди")
        }
    }

    var symbol: String {
        switch self {
        case .gift: "gift"
        case .saved: "list.bullet.rectangle.portrait"
        case .nearby: "mappin.and.ellipse"
        case .people: "person.2"
        }
    }
}

enum GiftRoute: Hashable {
    case ask(personID: UUID?, occasion: String?)
    case receipt(UUID)
}

enum PeopleRoute: Hashable {
    case person(UUID)
    case receipt(UUID)
}

/// One request that is printing right now.
struct PrintJob: Identifiable {
    let id = UUID()
    var request: GiftRequest
    var personID: UUID?
}

/// Tells a screen whether its tab is the one on show. Tabs stay alive in the
/// background so switching back is instant, and hidden ones use this to rest.
private struct ActiveTabKey: EnvironmentKey {
    static let defaultValue = true
}

extension EnvironmentValues {
    var isActiveTab: Bool {
        get { self[ActiveTabKey.self] }
        set { self[ActiveTabKey.self] = newValue }
    }
}

/// Which tab is open and where each tab's stack is.
@Observable
final class Router {
    var tab: AppTab = .gift
    var giftPath = NavigationPath()
    var savedPath = NavigationPath()
    var peoplePath = NavigationPath()
    var nearbyQuery: String?
    var printJob: PrintJob?
    /// True while the gift questions are open, so the tab bar steps aside.
    var isAsking = false

    func startGift(personID: UUID? = nil, occasion: String? = nil) {
        tab = .gift
        giftPath.append(GiftRoute.ask(personID: personID, occasion: occasion))
    }

    func startPrinting(_ request: GiftRequest, personID: UUID?) {
        printJob = PrintJob(request: request, personID: personID)
    }

    /// Opens a receipt on the Gift tab with only Home behind it,
    /// so going back never walks through the questions again.
    func showReceipt(_ id: UUID) {
        tab = .gift
        var path = NavigationPath()
        path.append(GiftRoute.receipt(id))
        giftPath = path
    }

    func showOnMap(_ query: String) {
        nearbyQuery = query
        tab = .nearby
    }

    func backToGiftHome() {
        giftPath = NavigationPath()
    }
}
