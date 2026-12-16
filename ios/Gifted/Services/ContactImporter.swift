import Contacts
import ContactsUI
import UIKit

/// Opens the iPhone's own contact picker so people can be added from Contacts.
/// The picker runs outside the app, so GIFTED only sees the contacts you tap
/// and doesn't need permission to read your whole address book.
final class ContactImporter: NSObject, CNContactPickerDelegate {
    static let shared = ContactImporter()

    private var completion: (([Person]) -> Void)?

    /// Shows the picker. You can tap one person, or several and then Done.
    func pick(_ completion: @escaping ([Person]) -> Void) {
        guard let presenter = Self.topViewController() else { return }
        self.completion = completion
        let picker = CNContactPickerViewController()
        picker.delegate = self
        presenter.present(picker, animated: true)
    }

    func contactPicker(_ picker: CNContactPickerViewController, didSelect contacts: [CNContact]) {
        let people = contacts.compactMap(Self.person(from:))
        completion?(people)
        completion = nil
    }

    func contactPickerDidCancel(_ picker: CNContactPickerViewController) {
        completion = nil
    }

    /// Turns a contact into a person, with their birthday if Contacts has one.
    private static func person(from contact: CNContact) -> Person? {
        let name = [contact.givenName, contact.familyName]
            .filter { !$0.isEmpty }
            .joined(separator: " ")
        let fallback = contact.isKeyAvailable(CNContactOrganizationNameKey) ? contact.organizationName : ""
        let finalName = name.isEmpty ? fallback : name
        guard !finalName.isEmpty else { return nil }

        var person = Person(name: finalName)
        if contact.isKeyAvailable(CNContactBirthdayKey), let birthday = contact.birthday {
            var parts = birthday
            // Some birthdays have no year. Any year works because it repeats yearly.
            if parts.year == nil || parts.year == NSDateComponentUndefined { parts.year = 2000 }
            parts.calendar = Calendar(identifier: .gregorian)
            if let date = parts.date {
                person.date = date
                person.occasion = "Birthday"
                person.repeatsYearly = true
                if let year = birthday.year, year != NSDateComponentUndefined,
                   let age = Calendar.current.dateComponents([.year], from: date, to: .now).year, age >= 0 {
                    person.age = age
                }
            }
        }
        return person
    }

    private static func topViewController() -> UIViewController? {
        let scene = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .first { $0.activationState == .foregroundActive }
            ?? UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first
        var top = scene?.windows.first(where: \.isKeyWindow)?.rootViewController
            ?? scene?.windows.first?.rootViewController
        while let presented = top?.presentedViewController { top = presented }
        return top
    }
}
