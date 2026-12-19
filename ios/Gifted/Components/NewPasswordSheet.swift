import SwiftUI

/// Shows after a password reset link opens the app: you're signed in,
/// and you pick a new password here.
struct NewPasswordSheet: View {
    @Environment(Account.self) private var account
    @Environment(\.dismiss) private var dismiss

    @State private var password = ""
    @State private var isWorking = false
    @State private var problem: String?
    @FocusState private var focused: Bool

    var body: some View {
        VStack(spacing: 14) {
            Text("Pick a new password")
                .font(.giftedDisplay(24))
                .foregroundStyle(Palette.espresso)
            Text("You're signed in\(account.email.map { " as \($0)" } ?? ""). Type a new password to finish.")
                .font(.giftedText(14))
                .foregroundStyle(Palette.ink)
                .multilineTextAlignment(.center)

            SecureField("New password (8 or more characters)", text: $password)
                .textContentType(.newPassword)
                .submitLabel(.done)
                .onSubmit(save)
                .focused($focused)
                .modifier(PaperBox())

            Button(action: save) {
                Group {
                    if isWorking { ProgressView().tint(Palette.espresso) } else { Text("Save new password") }
                }
            }
            .buttonStyle(.giftedPrimary)
            .disabled(password.count < 8 || isWorking)

            if let problem {
                Text(problem)
                    .font(.giftedText(13))
                    .foregroundStyle(Palette.deepPink)
                    .multilineTextAlignment(.center)
            }

            Button("Not now") {
                account.needsNewPassword = false
                dismiss()
            }
            .buttonStyle(.borderless)
            .font(.giftedText(14, weight: .medium))
            .foregroundStyle(Palette.ink)

            Spacer(minLength: 0)
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Palette.kraft.ignoresSafeArea())
        .presentationDetents([.medium])
        .onAppear { focused = true }
    }

    private func save() {
        guard password.count >= 8, !isWorking else { return }
        isWorking = true
        problem = nil
        Task {
            do {
                try await account.setNewPassword(password)
                dismiss()
            } catch {
                problem = (error as? LocalizedError)?.errorDescription ?? "That didn't save. Try again."
            }
            isWorking = false
        }
    }
}
