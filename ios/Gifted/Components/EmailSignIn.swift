import SwiftUI

/// Two steps: type your email, then type the code GIFTED emails you.
/// New emails get an account, so there's no separate sign-up.
struct EmailSignIn: View {
    @Environment(Account.self) private var account

    @State private var email = ""
    @State private var code = ""
    @State private var step = Step.email
    @State private var isWorking = false
    @State private var problem: String?
    @FocusState private var focus: Step?

    private enum Step { case email, code }

    var body: some View {
        VStack(spacing: 10) {
            switch step {
            case .email: emailStep
            case .code: codeStep
            }
            if let problem {
                Text(problem)
                    .font(.giftedText(13))
                    .foregroundStyle(Palette.deepPink)
                    .multilineTextAlignment(.center)
            }
        }
    }

    // MARK: Steps

    private var emailStep: some View {
        VStack(spacing: 10) {
            TextField("Your email", text: $email)
                .textContentType(.emailAddress)
                .keyboardType(.emailAddress)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .submitLabel(.send)
                .onSubmit(sendCode)
                .focused($focus, equals: .email)
                .modifier(BoxStyle())

            Button(action: sendCode) {
                label("Email me a sign-in code")
            }
            .buttonStyle(.giftedPrimary)
            .disabled(!emailLooksRight || isWorking)
        }
    }

    private var codeStep: some View {
        VStack(spacing: 10) {
            Text("I sent a code to \(trimmedEmail). Type it here.")
                .font(.giftedText(14))
                .foregroundStyle(Palette.espresso)
                .multilineTextAlignment(.center)

            TextField("Code from the email", text: $code)
                .textContentType(.oneTimeCode)
                .keyboardType(.numberPad)
                .font(.giftedMono(20, weight: .medium))
                .multilineTextAlignment(.center)
                .focused($focus, equals: .code)
                .modifier(BoxStyle())
                .onChange(of: code) { _, new in
                    // Digits only. Codes are 6 to 10 digits long.
                    let digits = String(new.filter(\.isNumber).prefix(10))
                    if digits != new { code = digits }
                }

            Button(action: signIn) {
                label("Sign in")
            }
            .buttonStyle(.giftedPrimary)
            .disabled(code.count < 6 || isWorking)

            HStack(spacing: 20) {
                Button("Send a new code", action: sendCode)
                Button("Use another email") {
                    step = .email
                    code = ""
                    problem = nil
                    focus = .email
                }
            }
            .buttonStyle(.borderless)
            .font(.giftedText(14, weight: .medium))
            .foregroundStyle(Palette.ink)
            .disabled(isWorking)
        }
    }

    @ViewBuilder
    private func label(_ text: String) -> some View {
        if isWorking {
            ProgressView().tint(Palette.espresso)
        } else {
            Text(text)
        }
    }

    // MARK: Actions

    private var trimmedEmail: String {
        email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    private var emailLooksRight: Bool {
        let parts = trimmedEmail.split(separator: "@")
        return parts.count == 2 && parts[1].contains(".") && !trimmedEmail.contains(" ")
    }

    private func sendCode() {
        guard emailLooksRight, !isWorking else { return }
        run {
            try await account.sendCode(to: trimmedEmail)
            step = .code
            code = ""
            focus = .code
        }
    }

    private func signIn() {
        guard code.count >= 6, !isWorking else { return }
        run {
            try await account.signIn(email: trimmedEmail, code: code)
            focus = nil
        }
    }

    private func run(_ work: @escaping () async throws -> Void) {
        isWorking = true
        problem = nil
        Task {
            do {
                try await work()
            } catch is CancellationError {
            } catch {
                problem = (error as? LocalizedError)?.errorDescription ?? "That didn't work. Try again."
            }
            isWorking = false
        }
    }
}

/// The paper box look used for text fields.
private struct BoxStyle: ViewModifier {
    func body(content: Content) -> some View {
        content
            .font(.giftedText(16))
            .foregroundStyle(Palette.espresso)
            .padding(.horizontal, 14)
            .frame(height: 48)
            .background(Palette.paper, in: RoundedRectangle(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(Palette.edge, lineWidth: 1))
    }
}
