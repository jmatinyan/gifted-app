import SwiftUI

struct HomeView: View {
    @Environment(GiftedStore.self) private var store
    @Environment(Account.self) private var account
    @Environment(Router.self) private var router
    @State private var showAccount = false

    var body: some View {
        Group {
            if store.hasOnboarded {
                home
            } else {
                WelcomeView()
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .giftedScreen()
        .sheet(isPresented: $showAccount) {
            AccountView()
        }
    }

    private var greeting: String {
        if let name = account.firstName { return L("Hi, \(name)", "Привет, \(name)") }
        return L("Hi there", "Привет")
    }

    private var accountButton: some View {
        Button {
            showAccount = true
        } label: {
            Group {
                if let letter = account.firstName?.prefix(1) {
                    Text(letter.uppercased())
                        .font(.giftedDisplay(17))
                } else {
                    Image(systemName: "person")
                        .font(.system(size: 16, weight: .semibold))
                }
            }
            .foregroundStyle(Palette.espresso)
            .frame(width: 40, height: 40)
            .background(Palette.paper, in: Circle())
            .overlay(Circle().stroke(Palette.edge, lineWidth: 1))
            .frame(width: 44, height: 44)
            .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(L("Account", "Аккаунт"))
    }

    private var home: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                HStack {
                    GiftedHeader()
                    Spacer()
                    LanguageButton()
                    accountButton
                }

                ScreenTitle(title: greeting, subtitle: L("Who are we finding a gift for?", "Для кого ищем подарок?"))

                peopleRow

                VStack(alignment: .leading, spacing: 12) {
                    SectionLabel(title: L("Occasions", "Поводы"), swatch: Palette.swatchOccasion)
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 10)], spacing: 10) {
                        ForEach(GiftOptions.occasions.filter { $0 != "Other" }, id: \.self) { occasion in
                            Button {
                                router.startGift(occasion: occasion)
                            } label: {
                                Text(Words.show(occasion))
                                    .font(.giftedMono(13))
                                    .foregroundStyle(Palette.espresso)
                                    .lineLimit(2)
                                    .multilineTextAlignment(.leading)
                                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                                    .padding(.horizontal, 14)
                                    .background(Palette.paper, in: TicketShape())
                                    .overlay(TicketShape().stroke(Palette.edge, lineWidth: 1))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                let upcoming = store.upcoming(limit: 3)
                if !upcoming.isEmpty {
                    VStack(alignment: .leading, spacing: 12) {
                        SectionLabel(title: L("Coming up", "Скоро"), swatch: Palette.swatchAge)
                        ForEach(upcoming, id: \.person.id) { item in
                            Button {
                                router.startGift(personID: item.person.id, occasion: item.person.occasion)
                            } label: {
                                PaperCard {
                                    HStack(spacing: 12) {
                                        Avatar(person: item.person, size: 40)
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(item.person.name)
                                                .font(.giftedText(16, weight: .semibold))
                                            Text(item.person.occasion.map(Words.show) ?? L("Special day", "Особый день"))
                                                .font(.giftedText(13))
                                                .foregroundStyle(Palette.ink)
                                        }
                                        Spacer()
                                        Text(Fmt.days(item.days))
                                            .font(.giftedMono(13, weight: .medium))
                                            .foregroundStyle(item.days <= 7 ? Palette.deepPink : Palette.ink)
                                    }
                                    .foregroundStyle(Palette.espresso)
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                let saved = store.savedReceipts.prefix(3)
                if !saved.isEmpty {
                    VStack(alignment: .leading, spacing: 12) {
                        SectionLabel(title: L("Saved receipts", "Сохранённые чеки"), swatch: Palette.swatchBudget) {
                            Button(L("See all", "Все")) { router.tab = .saved }
                                .font(.giftedText(14, weight: .medium))
                                .foregroundStyle(Palette.ink)
                        }
                        ForEach(Array(saved)) { receipt in
                            Button {
                                router.showReceipt(receipt.id)
                            } label: {
                                ReceiptRow(receipt: receipt)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 8)
            .padding(.bottom, 24)
        }
    }

    private var peopleRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(alignment: .top, spacing: 16) {
                Button {
                    router.startGift()
                } label: {
                    VStack(spacing: 6) {
                        Image(systemName: "plus")
                            .font(.system(size: 20, weight: .semibold))
                            .foregroundStyle(Palette.espresso)
                            .frame(width: 56, height: 56)
                            .background(Palette.pink, in: Circle())
                        Text(L("Someone new", "Кто-то новый"))
                            .font(.giftedText(12, weight: .medium))
                            .foregroundStyle(Palette.espresso)
                    }
                }
                .buttonStyle(.plain)

                ForEach(store.people) { person in
                    Button {
                        router.startGift(personID: person.id, occasion: person.occasion)
                    } label: {
                        VStack(spacing: 6) {
                            Avatar(person: person, size: 56)
                            Text(person.firstName)
                                .font(.giftedText(12))
                                .foregroundStyle(Palette.espresso)
                                .lineLimit(1)
                        }
                        .frame(width: 64)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(L("Find a gift for \(person.name)", "Найти подарок для \(person.name)"))
                }
            }
            .padding(.vertical, 2)
        }
    }
}

/// One saved receipt in a list.
struct ReceiptRow: View {
    @Environment(GiftedStore.self) private var store
    var receipt: Receipt

    var body: some View {
        let name = store.person(receipt.personID)?.firstName ?? receipt.request.name
        PaperCard {
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(L("Five picks for \(name)", "Пять идей для \(name)"))
                        .font(.giftedDisplay(17))
                    Text("\(Words.show(receipt.request.occasion)) · \(Fmt.budget(receipt.request.budgetMax))")
                        .font(.giftedText(13))
                        .foregroundStyle(Palette.ink)
                    Text(receipt.picks.prefix(3).map(\.title).joined(separator: ", "))
                        .font(.giftedText(13))
                        .foregroundStyle(Palette.muted)
                        .lineLimit(1)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 4) {
                    Text("#\(Fmt.receiptNumber(receipt.number))")
                        .font(.giftedMono(12, weight: .medium))
                    Text(Fmt.monthDay(receipt.createdAt))
                        .font(.giftedMono(12))
                        .foregroundStyle(Palette.ink)
                }
            }
            .foregroundStyle(Palette.espresso)
        }
    }
}

/// What a new person sees first: Tag waves, and the gift comes before any sign-in.
private struct WelcomeView: View {
    @Environment(GiftedStore.self) private var store
    @Environment(Account.self) private var account
    @Environment(Router.self) private var router
    @State private var showSignIn = false
    @State private var signInSize: PresentationDetent = .medium
    @State private var keyboard = KeyboardObserver()

    var body: some View {
        // On small phones the page scrolls instead of pushing the buttons off screen.
        ViewThatFits(in: .vertical) {
            content
            ScrollView { content.padding(.vertical, 8) }
        }
        .overlay(alignment: .topTrailing) {
            LanguageButton().padding(.trailing, 16).padding(.top, 4)
        }
        .sheet(isPresented: $showSignIn) {
            // Scrolls, so the email box you're typing in stays above the keyboard.
            ScrollView {
                VStack(spacing: 16) {
                    SignInPanel(title: L("Welcome back", "С возвращением"), subtitle: L("Sign in to pick up where you left off.", "Войдите, чтобы продолжить с того же места."))
                    Button(L("Keep going without signing in", "Продолжить без входа")) {
                        showSignIn = false
                        store.finishOnboarding()
                    }
                    .font(.giftedText(15, weight: .medium))
                    .foregroundStyle(Palette.ink)
                }
                .padding(24)
            }
            .scrollDismissesKeyboard(.interactively)
            .presentationDetents([.medium, .large], selection: $signInSize)
            .presentationBackground(Palette.kraft)
            // The sheet grows to full height while you type, so there's room above the keyboard.
            .onChange(of: keyboard.isVisible) { _, isUp in
                if isUp { withAnimation { signInSize = .large } }
            }
        }
        .onChange(of: account.isSignedIn) { _, signedIn in
            if signedIn {
                showSignIn = false
                store.finishOnboarding()
            }
        }
    }

    private var content: some View {
        VStack(spacing: 20) {
            Spacer(minLength: 8)
            WelcomeReceipt()
            // The room goes between the receipt and the words, so the words sit just above the buttons.
            Spacer(minLength: 20)
            VStack(alignment: .leading, spacing: 12) {
                Text(L("Let's find your first gift.", "Найдём ваш первый подарок."))
                    .font(.giftedDisplay(32, weight: .bold))
                    .foregroundStyle(Palette.espresso)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                Text(L("Tell GIFTED who it's for, the occasion and the vibe. It prints five ideas and shows which shops nearby have them.", "Расскажите GIFTED, для кого подарок, какой повод и стиль. Он напечатает пять идей и покажет, в каких магазинах рядом они есть."))
                    .font(.giftedText(16))
                    .foregroundStyle(Palette.ink)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.bottom, 8)
            VStack(spacing: 12) {
                Button(L("Start my first gift", "Начать первый подарок")) {
                    store.finishOnboarding()
                    router.startGift()
                }
                .buttonStyle(.giftedPrimary)

                Button(L("I already have an account", "У меня уже есть аккаунт")) { showSignIn = true }
                    .buttonStyle(.giftedSecondary)
            }
        }
        .padding(24)
    }
}
