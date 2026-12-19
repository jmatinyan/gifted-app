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

/// Every way to sign in: Apple, Google, or email.
struct SignInPanel: View {
    var title = L("Save your gifts", "Сохраните подарки")
    var subtitle: String? = L("Sign in to keep your receipts and people safe if you change phones.", "Войдите, чтобы чеки и люди сохранились, если вы смените телефон.")

    var body: some View {
        VStack(spacing: 12) {
            VStack(spacing: 4) {
                Text(title)
                    .font(.giftedDisplay(22))
                    .foregroundStyle(Palette.espresso)
                if let subtitle {
                    Text(subtitle)
                        .font(.giftedText(14))
                        .foregroundStyle(Palette.ink)
                        .multilineTextAlignment(.center)
                }
            }
            .padding(.bottom, 4)

            SocialSignIn()

            HStack(spacing: 10) {
                Rectangle().fill(Palette.edge.opacity(0.5)).frame(height: 1)
                Text(L("or use email", "или по почте"))
                    .font(.giftedText(13))
                    .foregroundStyle(Palette.ink)
                    .fixedSize()
                Rectangle().fill(Palette.edge.opacity(0.5)).frame(height: 1)
            }
            .padding(.vertical, 2)

            EmailSignIn()
        }
    }
}
