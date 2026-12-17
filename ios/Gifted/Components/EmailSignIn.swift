import SwiftUI

/// Email sign-in: sign in with a password, create an account, reset a
/// forgotten password, or get a one-time sign-in link by email instead.
/// Links in GIFTED's emails open the app and finish signing you in.
struct EmailSignIn: View {
    @Environment(Account.self) private var account

    @State private var mode = Mode.signIn
    @State private var name = ""
    @State private var email = ""
    @State private var password = ""
    @State private var isWorking = false
    @State private var problem: String?
    @State private var note: String?
    @FocusState private var focus: Field?

    private enum Mode {
        case signIn          // email and password
        case create          // name, email and password
        case forgot          // email, to get a reset link
        case linkEmail       // email, to get a one-time sign-in link
        case sentWelcome     // waiting for the welcome email's link
        case sentReset       // waiting for the reset email's link
        case sentLink        // waiting for the sign-in email's link
    }

    private enum Field { case name, email, password }

    private var isWaiting: Bool { [.sentWelcome, .sentReset, .sentLink].contains(mode) }

    var body: some View {
        VStack(spacing: 10) {
            if let heading {
                Text(heading)
                    .font(.giftedText(14))
                    .foregroundStyle(Palette.espresso)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if isWaiting {
                Image(systemName: "envelope.open")
                    .font(.system(size: 30))
                    .foregroundStyle(Palette.espresso)
                    .padding(.vertical, 4)
            } else {
                fields

                Button(action: mainAction) {
                    Group {
                        if isWorking { ProgressView().tint(Palette.espresso) } else { Text(mainLabel) }
                    }
                }
                .buttonStyle(.giftedPrimary)
                .disabled(!canSubmit || isWorking)
            }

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
            TextField(L("Your name", "Ваше имя"), text: $name)
                .textContentType(.name)
                .submitLabel(.next)
                .onSubmit { focus = .email }
                .focused($focus, equals: .name)
                .modifier(PaperBox())
        }

        TextField(L("Email", "Почта"), text: $email)
            .textContentType(.emailAddress)
            .keyboardType(.emailAddress)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .submitLabel(needsPassword ? .next : .send)
            .onSubmit {
                if needsPassword {
                    focus = .password
                } else {
                    mainAction()
                }
            }
            .focused($focus, equals: .email)
            .modifier(PaperBox())

        if needsPassword {
            SecureField(mode == .signIn ? L("Password", "Пароль") : L("Password (8 or more characters)", "Пароль (не меньше 8 символов)"), text: $password)
                .textContentType(mode == .signIn ? .password : .newPassword)
                .submitLabel(.go)
                .onSubmit(mainAction)
                .focused($focus, equals: .password)
                .modifier(PaperBox())
        }
    }

    private var needsPassword: Bool { mode == .signIn || mode == .create }

    @ViewBuilder
    private var links: some View {
        VStack(spacing: 8) {
            switch mode {
            case .signIn:
                HStack(spacing: 20) {
                    link(L("Forgot password?", "Забыли пароль?")) { go(.forgot) }
                    link(L("Email me a sign-in link", "Прислать ссылку для входа")) { go(.linkEmail) }
                }
                link(L("New to GIFTED? Create an account", "Впервые в GIFTED? Создайте аккаунт"), bold: true) { go(.create) }
            case .create:
                link(L("Already have an account? Sign in", "Уже есть аккаунт? Войти"), bold: true) { go(.signIn) }
            case .forgot, .linkEmail:
                link(L("Back to sign in", "Назад ко входу")) { go(.signIn) }
            case .sentWelcome:
                link(L("Send the email again", "Отправить письмо ещё раз")) { resendWelcome() }
                link(L("Back to sign in", "Назад ко входу")) { go(.signIn) }
            case .sentReset:
                link(L("Send the email again", "Отправить письмо ещё раз")) { sendReset() }
                link(L("Back to sign in", "Назад ко входу")) { go(.signIn) }
            case .sentLink:
                link(L("Send the email again", "Отправить письмо ещё раз")) { sendLink() }
                link(L("Use another email", "Другая почта")) { go(.linkEmail) }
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
            .fixedSize(horizontal: false, vertical: true)
    }

    // MARK: Wording

    private var heading: String? {
        switch mode {
        case .signIn, .create: nil
        case .forgot: L("Type your email and I'll send you a link to set a new password.", "Введите почту, и я пришлю ссылку, чтобы задать новый пароль.")
        case .linkEmail: L("Type your email and I'll send you a link that signs you in. No password needed.", "Введите почту, и я пришлю ссылку для входа. Пароль не нужен.")
        case .sentWelcome: L("Almost done. Open the email I sent to \(cleanEmail) on this iPhone and tap the link to finish making your account.", "Почти готово. Откройте на этом iPhone письмо, которое я отправил на \(cleanEmail), и нажмите ссылку, чтобы закончить создание аккаунта.")
        case .sentReset: L("Open the email I sent to \(cleanEmail) on this iPhone and tap the link. GIFTED opens so you can pick a new password.", "Откройте на этом iPhone письмо, которое я отправил на \(cleanEmail), и нажмите ссылку. Откроется GIFTED, и вы зададите новый пароль.")
        case .sentLink: L("Open the email I sent to \(cleanEmail) on this iPhone and tap the link to sign in.", "Откройте на этом iPhone письмо, которое я отправил на \(cleanEmail), и нажмите ссылку, чтобы войти.")
        }
    }

    private var mainLabel: String {
        switch mode {
        case .signIn: L("Sign in", "Войти")
        case .create: L("Create account", "Создать аккаунт")
        case .forgot: L("Email me a reset link", "Прислать ссылку для сброса")
        case .linkEmail: L("Email me a sign-in link", "Прислать ссылку для входа")
        case .sentWelcome, .sentReset, .sentLink: ""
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
        case .forgot, .linkEmail: emailLooksRight
        case .sentWelcome, .sentReset, .sentLink: false
        }
    }

    // MARK: Actions

    private func go(_ newMode: Mode) {
        mode = newMode
        problem = nil
        note = nil
        account.linkProblem = nil
        if !needsPassword { password = "" }
        focus = isWaiting ? nil : .email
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
                    go(.sentWelcome)
                    note = L("Your email isn't confirmed yet, so I sent the welcome email again.", "Почта ещё не подтверждена, поэтому я снова отправил приветственное письмо.")
                }
            }
        case .create:
            run {
                let signedIn = try await account.createAccount(name: name, email: cleanEmail, password: password)
                if !signedIn { go(.sentWelcome) }
            }
        case .forgot:
            sendReset()
        case .linkEmail:
            sendLink()
        case .sentWelcome, .sentReset, .sentLink:
            break
        }
    }

    private func sendReset() {
        run {
            try await account.sendPasswordReset(to: cleanEmail)
            if mode == .sentReset { note = L("Sent again. Check your email.", "Отправил ещё раз. Проверьте почту.") }
            else { go(.sentReset) }
        }
    }

    private func sendLink() {
        run {
            try await account.sendSignInLink(to: cleanEmail)
            if mode == .sentLink { note = L("Sent again. Check your email.", "Отправил ещё раз. Проверьте почту.") }
            else { go(.sentLink) }
        }
    }

    private func resendWelcome() {
        run {
            try await account.resendConfirmation(to: cleanEmail)
            note = L("Sent again. Check your email.", "Отправил ещё раз. Проверьте почту.")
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
                problem = (error as? LocalizedError)?.errorDescription ?? L("That didn't work. Try again.", "Не получилось. Попробуйте снова.")
            }
            isWorking = false
        }
    }
}

/// The paper box look used for text fields.
struct PaperBox: ViewModifier {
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
