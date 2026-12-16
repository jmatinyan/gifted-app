import SwiftUI
import UIKit
import Observation

/// Knows when the keyboard is up, so the nav bar can step aside instead of riding on top of it.
@Observable
final class KeyboardObserver {
    private(set) var isVisible = false
    @ObservationIgnored private var tokens: [NSObjectProtocol] = []

    init() {
        let center = NotificationCenter.default
        tokens.append(center.addObserver(forName: UIResponder.keyboardWillShowNotification, object: nil, queue: .main) { [weak self] _ in
            self?.isVisible = true
        })
        tokens.append(center.addObserver(forName: UIResponder.keyboardWillHideNotification, object: nil, queue: .main) { [weak self] _ in
            self?.isVisible = false
        })
    }

    deinit {
        for token in tokens { NotificationCenter.default.removeObserver(token) }
    }
}

/// Puts the keyboard away when you tap anywhere that isn't a text box.
/// It watches taps on the whole window without blocking buttons, sliders or scrolling.
enum KeyboardDismisser {
    private static let helper = Helper()

    static func install() {
        guard let window = UIApplication.shared.connectedScenes
            .compactMap({ $0 as? UIWindowScene })
            .flatMap(\.windows)
            .first(where: \.isKeyWindow) ?? UIApplication.shared.connectedScenes
            .compactMap({ $0 as? UIWindowScene }).first?.windows.first
        else { return }
        if window.gestureRecognizers?.contains(where: { $0.name == Helper.name }) == true { return }

        let tap = UITapGestureRecognizer(target: helper, action: #selector(Helper.tapped(_:)))
        tap.name = Helper.name
        tap.cancelsTouchesInView = false
        tap.delegate = helper
        window.addGestureRecognizer(tap)
    }

    private final class Helper: NSObject, UIGestureRecognizerDelegate {
        static let name = "gifted.dismissKeyboard"

        @objc func tapped(_ tap: UITapGestureRecognizer) {
            tap.view?.endEditing(true)
        }

        /// Taps inside a text box keep the keyboard up.
        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
            var view = touch.view
            while let current = view {
                if current is UITextField || current is UITextView { return false }
                view = current.superview
            }
            return true
        }

        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool {
            true
        }
    }
}

extension View {
    /// Adds the tap-anywhere keyboard dismissal once the window exists.
    func dismissesKeyboardOnTap() -> some View {
        onAppear {
            DispatchQueue.main.async { KeyboardDismisser.install() }
        }
    }
}
