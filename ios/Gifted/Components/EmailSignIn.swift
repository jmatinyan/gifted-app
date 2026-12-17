import SwiftUI

/// Email sign-in: sign in with a password, create an account, reset a
/// forgotten password, or get a one-time code by email instead.
struct EmailSignIn: View {
    @Environment(Account.self) private var account

    @State private var mode = Mode.signIn
    @State private var name = ""
    @State private var email = ""
    @State private var password = ""
    @State private var code = ""
    @State private var isWorking = false
    @State private var problem: String?
    @State private var note: String?
    @FocusState private var focus: Field?

    private enum Mode {
        case signIn          // email and password
        case create          // name, email and password
        case confirm         // code from the welcome email
        case forgot          // email, to get a reset code
        case reset           // reset code and a new password
        case codeEmail       // email, to get a one-time sign-in code
        case codeEntry       // the one-time sign-in code
    }

    private enum Field { case name, email, password, code }

    var body: some View {
        VStack(spacing: 10) {
            if let heading {
                Text(heading)
                    .font(.giftedText(14))
                    .foregroundStyle(Palette.espresso)
                    .multilineTextAlignment(.center)
            }

            fields

            Button(action: mainAction) {
                Group {
                    if isWorking { ProgressView().tint(Palette.espresso) } else { Text(mainLabel) }
                }
            }
            .buttonStyle(.giftedPrimary)
            .disabled(!canSubmit || isWorking)

            if let problem {
                message(problem, color: Palette.deepPink)
            } else if let note {
                message(note, color: Palette.ink)
            }

            links
        }
        .animation(.easeOut(duration: 0.2), value: mode)
    }

    // MARK: Fields

    @ViewBuilder
    private var fields: some View {
        if mode == .create {
            TextField("Your name", text: $name)
                .textContentType(.name)
                .submitLabel(.next)
                .onSubmit { focus = .email }
                .focused($focus, equals: .name)
                .modifier(BoxStyle())
        }

        if [.signIn, .create, .forgot, .codeEmail].contains(mode) {
            TextField("Email", text: $email)
                .textContentType(.emailAddress)
                .keyboardType(.emailAddress)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .submitLabel(mode == .signIn || mode == .create ? .next : .send)
                .onSubmit {
                    if mode == .signIn || mode == .create {
                        focus = .password
                    } else {
                        mainAction()
                    }
                }
                .focused($focus, equals: .email)
                .modifier(BoxStyle())
        }

        if [.confirm, .reset, .codeEntry].contains(mode) {
            TextField("Code from the email", text: $code)
                .textContentType(.oneTimeCode)
                .keyboardType(.numberPad)
                .font(.giftedMono(20, weight: .medium))
                .multilineTextAlignment(.center)
                .focused($focus, equals: .code)
                .modifier(BoxStyle())
                .onChange(of: code) { _, new in
                    let digits = String(new.filter(\.isNumber).prefix(10))
                    if digits != new { code = digits }
                }
        }

        if [.signIn, .create, .reset].contains(mode) {
            SecureField(mode == .signIn ? "Password" : "New password (8 or more characters)", text: $password)
                .textContentType(mode == .signIn ? .password : .newPassword)
                .submitLabel(.go)
                .onSubmit(mainAction)
                .focused($focus, equals: .password)
                .modifier(BoxStyle())
        }
    }

    @ViewBuilder
    private var links: some View {
        VStack(spacing: 8) {
            switch mode {
            case .signIn:
                HStack(spacing: 20) {
                    link("Forgot password?") { go(.forgot) }
                    link("Email me a code instead") { go(.codeEmail) }
                }
                link("New to GIFTED? Create an account", bold: true) { go(.create) }
            case .create:
                link("Already have an account? Sign in", bold: true) { go(.signIn) }
            case .confirm:
                link("Send the email again") { resendConfirmation() }
                link("Back to sign in") { go(.signIn) }
            case .forgot, .codeEmail:
                link("Back to sign in") { go(.signIn) }
            case .reset:
                link("Send a new code") { sendReset() }
                link("Back to sign in") { go(.signIn) }
            case .codeEntry:
                link("Send a new code") { sendCode() }
                link("Use another email") { go(.codeEmail) }
            }
        }
        .disabled(isWorking)
    }

    private func link(_ text: String, bold: Bool = false, action: @escaping () -> Void) -> some View {
        Button(text, action: action)
            .buttonStyle(.borderless)
            .font(.giftedText(14, weight: bold ? .semibold : .medium))
            .foregroundStyle(bold ? Palette.espresso : Palette.ink)
    }

    private func message(_ text: String, color: Color) -> some View {
        Text(text)
            .font(.giftedText(13))
            .foregroundStyle(color)
            .multilineTextAlignment(.center)
    }

    // MARK: Wording

    private var heading: String? {
        switch mode {
        case .signIn, .create: nil
        case .confirm: "I sent a code to \(cleanEmail). Type it here to finish making your account."
        case .forgot: "Type your email and I'll send you a code to set a new password."
        case .reset: "Type the code I sent to \(cleanEmail), then pick a new password."
        case .codeEmail: "Type your email and I'll send you a one-time sign-in code."
        case .codeEntry: "I sent a code to \(cleanEmail). Type it here."
        }
    }

    private var mainLabel: String {
        switch mode {
        case .signIn: "Sign in"
        case .create: "Create account"
        case .confirm: "Confirm and sign in"
        case .forgot: "Email me a reset code"
        case .reset: "Save new password"
        case .codeEmail: "Email me a code"
        case .codeEntry: "Sign in"
        }
    }

    // MARK: Checks

    private var cleanEmail: String {
        email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    private var emailLooksRight: Bool {
        let parts = cleanEmail.split(separator: "@")
        return parts.count == 2 && parts[1].contains(".") && !cleanEmail.contains(" ")
    }

    private var canSubmit: Bool {
        switch mode {
        case .signIn: emailLooksRight && !password.isEmpty
        case .create: emailLooksRight && password.count >= 8
        case .forgot, .codeEmail: emailLooksRight
        case .confirm, .codeEntry: code.count >= 6
        case .reset: code.count >= 6 && password.count >= 8
        }
    }

    // MARK: Actions

    private func go(_ newMode: Mode) {
        mode = newMode
        problem = nil
        note = nil
        code = ""
        if newMode != .signIn && newMode != .create { password = "" }
        focus = [.confirm, .reset, .codeEntry].contains(newMode) ? .code : .email
    }

    private func mainAction() {
        guard canSubmit, !isWorking else { return }
        switch mode {
        case .signIn:
            run {
                do {
                    try await account.signIn(email: cleanEmail, password: password)
                } catch SupabaseError.needsConfirming {
                    try await account.resendConfirmation(to: cleanEmail)
                    go(.confirm)
                    note = "Your email isn't confirmed yet, so I sent a new code."
                }
            }
        case .create:
            run {
                let signedIn = try await account.createAccount(name: name, email: cleanEmail, password: password)
                if !signedIn { go(.confirm) }
            }
        case .confirm:
            run { try await account.confirmAccount(email: cleanEmail, code: code) }
        case .forgot:
            sendReset()
        case .reset:
            run { try await account.resetPassword(email: cleanEmail, code: code, newPassword: password) }
        case .codeEmail:
            sendCode()
        case .codeEntry:
            run { try await account.signIn(email: cleanEmail, code: code) }
        }
    }

    private func sendReset() {
        run {
            try await account.sendPasswordReset(to: cleanEmail)
            go(.reset)
        }
    }

    private func sendCode() {
        run {
            try await account.sendCode(to: cleanEmail)
            go(.codeEntry)
        }
    }

    private func resendConfirmation() {
        run {
            try await account.resendConfirmation(to: cleanEmail)
            note = "Sent. Check your email for the new code."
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
