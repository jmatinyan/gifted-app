import AuthenticationServices
import SwiftUI

struct AppleSignInButton: View {
    @Environment(Account.self) private var account

    var body: some View {
        SignInWithAppleButton(.continue) { request in
            account.prepare(request)
        } onCompletion: { result in
            account.finish(result)
        }
        .signInWithAppleButtonStyle(.black)
        .frame(height: 50)
        .clipShape(RoundedRectangle(cornerRadius: 10))
    }
}
