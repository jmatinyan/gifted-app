import SwiftUI

/// Shown while the receipt prints. People who aren't signed in see the sign-in
/// choices here, so the wait does double duty, and can skip it.
struct PrintingSheet: View {
    @Environment(GiftedStore.self) private var store
    @Environment(Account.self) private var account
    @Environment(Router.self) private var router

    let job: PrintJob

    private enum Phase: Equatable {
        case printing
        case ready(UUID)
        case failed(String)
    }

    @State private var phase = Phase.printing
    @State private var skippedSignIn = false
    @State private var attempt = 0

    var body: some View {
        // Scrolls, so the email box stays above the keyboard while you sign in.
        ScrollView {
            VStack(spacing: 20) {
                HStack {
                    Spacer()
                    CloseButton(label: L("Cancel", "Отмена")) { router.printJob = nil }
                }
                .padding(.top, 4)

                switch phase {
                case .printing, .ready:
                    PrinterAnimation(name: job.request.name, isDone: phase != .printing)
                case .failed(let message):
                    VStack(spacing: 12) {
                        TagView(pose: .smiling, height: 90)
                        Text(message)
                            .font(.giftedText(16))
                            .foregroundStyle(Palette.espresso)
                            .multilineTextAlignment(.center)
                        Button(L("Try again", "Попробовать снова")) {
                            phase = .printing
                            attempt += 1
                        }
                        .buttonStyle(.giftedPrimary)
                    }
                    .padding(.top, 12)
                }

                if !isFailed && !account.isSignedIn && !skippedSignIn {
                    SignInPanel(subtitle: L("While your picks print, sign in to keep \(job.request.name)'s receipt.", "Пока идеи печатаются, войдите, чтобы сохранить чек для \(job.request.name)."))
                    Button(L("Not now, just show my ideas", "Не сейчас, просто покажите идеи")) {
                        skippedSignIn = true
                        finishIfReady()
                    }
                    .font(.giftedText(15, weight: .medium))
                    .foregroundStyle(Palette.ink)
                    .padding(.top, 2)
                }

                Spacer(minLength: 0)
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 16)
        }
        .scrollDismissesKeyboard(.interactively)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Palette.kraft.ignoresSafeArea())
        .presentationDetents([.large])
        .interactiveDismissDisabled(phase == .printing)
        .task(id: attempt) { await fetch() }
        .onChange(of: account.isSignedIn) { _, _ in finishIfReady() }
    }

    private var isFailed: Bool {
        if case .failed = phase { return true }
        return false
    }

    private func fetch() async {
        do {
            let response = try await GiftClient().picks(for: job.request)
            let receipt = store.makeReceipt(request: job.request, response: response, personID: job.personID)
            phase = .ready(receipt.id)
            finishIfReady()
        } catch is CancellationError {
            return
        } catch {
            phase = .failed((error as? LocalizedError)?.errorDescription ?? GiftError.badResponse.errorDescription!)
        }
    }

    /// Goes to the receipt once it's printed and the sign-in choice is made.
    private func finishIfReady() {
        guard case .ready(let id) = phase, account.isSignedIn || skippedSignIn else { return }
        router.printJob = nil
        router.showReceipt(id)
    }
}

/// A strip of receipt paper that feeds out of a slot while Tag laughs.
private struct PrinterAnimation: View {
    var name: String
    var isDone: Bool
    @State private var feed = false
    private let lineWidths: [CGFloat] = [140, 110, 150, 90]

    var body: some View {
        VStack(spacing: 0) {
            TagView(pose: .laughing, height: 80)
                .padding(.bottom, 8)
            Capsule()
                .fill(Palette.espresso)
                .frame(width: 200, height: 10)
            VStack(alignment: .leading, spacing: 8) {
                Text(L("PRINTING FOR \(name.uppercased())", "ПЕЧАТАЮ ДЛЯ: \(name.uppercased())"))
                    .font(.giftedMono(12, weight: .semibold))
                ForEach(0..<4, id: \.self) { i in
                    RoundedRectangle(cornerRadius: 2)
                        .fill(Palette.twine)
                        .frame(width: lineWidths[i], height: 6)
                }
            }
            .foregroundStyle(Palette.espresso)
            .padding(16)
            .frame(width: 180, height: feed ? 120 : 30, alignment: .top)
            .clipped()
            .background(Palette.paper, in: ReceiptShape(tooth: 8, zigzagTop: false))
            .animation(.easeInOut(duration: 1.6).repeatForever(autoreverses: true), value: feed)

            Text(isDone ? L("Your picks are ready", "Идеи готовы") : L("Finding five good ideas…", "Ищу пять хороших идей…"))
                .font(.giftedDisplay(20, weight: .medium))
                .foregroundStyle(Palette.espresso)
                .padding(.top, 20)
        }
        .onAppear { feed = true }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(isDone ? L("Your picks are ready", "Идеи готовы") : L("Printing gift ideas for \(name)", "Печатаю идеи подарков для \(name)"))
    }
}
