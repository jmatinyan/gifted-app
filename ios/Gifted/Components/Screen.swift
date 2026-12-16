import SwiftUI

extension View {
    /// Kraft paper behind a whole screen, with the navigation bar to match.
    func giftedScreen() -> some View {
        self
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .background(Palette.kraft.ignoresSafeArea())
            .toolbarBackground(Palette.kraft, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
    }
}

/// A big serif title with an optional line under it.
struct ScreenTitle: View {
    var title: String
    var subtitle: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.giftedDisplay(30, weight: .bold))
                .foregroundStyle(Palette.espresso)
                .accessibilityAddTraits(.isHeader)
            if let subtitle {
                Text(subtitle)
                    .font(.giftedText(15))
                    .foregroundStyle(Palette.ink)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Sign in with Apple, with Google and email shown for later.
struct SignInPanel: View {
    @Environment(Account.self) private var account
    var title = "Save your gifts"
    var subtitle = "Sign in to keep your receipts and people safe if you change phones."

    var body: some View {
        VStack(spacing: 12) {
            VStack(spacing: 4) {
                Text(title)
                    .font(.giftedDisplay(22))
                    .foregroundStyle(Palette.espresso)
                Text(subtitle)
                    .font(.giftedText(14))
                    .foregroundStyle(Palette.ink)
                    .multilineTextAlignment(.center)
            }
            .padding(.bottom, 4)

            AppleSignInButton()

            Button {} label: {
                Label("Continue with Google", systemImage: "g.circle")
            }
            .buttonStyle(.giftedSecondary)
            .disabled(true)
            .overlay(alignment: .trailing) { SoonBadge().padding(.trailing, 12) }

            Button {} label: {
                Label("Continue with email", systemImage: "envelope")
            }
            .buttonStyle(.giftedSecondary)
            .disabled(true)
            .overlay(alignment: .trailing) { SoonBadge().padding(.trailing, 12) }

            if let error = account.lastError {
                Text(error)
                    .font(.giftedText(13))
                    .foregroundStyle(Palette.deepPink)
                    .multilineTextAlignment(.center)
            }
        }
    }
}

private struct SoonBadge: View {
    var body: some View {
        Text("Soon")
            .font(.giftedMono(11, weight: .medium))
            .foregroundStyle(Palette.ink)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(Palette.oat, in: Capsule())
            .accessibilityLabel("Coming soon")
    }
}
