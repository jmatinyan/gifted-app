import SwiftUI

/// The five picks, printed as a gift receipt.
struct ReceiptView: View {
    @Environment(GiftedStore.self) private var store
    @Environment(Router.self) private var router
    @Environment(\.dismiss) private var dismiss

    let receiptID: UUID

    var body: some View {
        Group {
            if let receipt = store.receipt(receiptID) {
                content(receipt)
            } else {
                VStack(spacing: 12) {
                    TagView(pose: .smiling, height: 90)
                    Text("This receipt isn't here anymore.")
                        .font(.giftedText(16))
                        .foregroundStyle(Palette.espresso)
                    Button("Go back") { dismiss() }
                        .buttonStyle(.giftedSecondary)
                        .frame(width: 200)
                }
                .padding(.top, 80)
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .giftedScreen()
    }

    private func content(_ receipt: Receipt) -> some View {
        let person = store.person(receipt.personID)
        let firstName = person?.firstName ?? receipt.request.name.split(separator: " ").first.map(String.init) ?? receipt.request.name

        return ScrollView {
            VStack(spacing: 16) {
                HStack {
                    Spacer()
                    CloseButton { dismiss() }
                        .padding(.trailing, -10)
                }

                paper(receipt, firstName: firstName)

                VStack(spacing: 10) {
                    if receipt.isSaved {
                        Button {
                            if let id = receipt.personID {
                                router.tab = .people
                                router.peoplePath = NavigationPath([PeopleRoute.person(id)])
                            }
                        } label: {
                            Label("Saved to \(firstName)'s page", systemImage: "checkmark")
                        }
                        .buttonStyle(.giftedSecondary)
                    } else {
                        Button("Save receipt to \(firstName)'s page") {
                            withAnimation { store.saveReceipt(receipt.id) }
                        }
                        .buttonStyle(.giftedPrimary)
                    }

                    Button("Print 5 new ideas") {
                        var again = receipt.request
                        again.avoid = Array((receipt.request.avoid + receipt.picks.map(\.title)).suffix(20))
                        router.startPrinting(again, personID: receipt.personID)
                    }
                    .buttonStyle(.giftedSecondary)

                    Button("See on the map") {
                        router.showOnMap(receipt.picks.first?.searchQuery ?? "gift shop")
                    }
                    .buttonStyle(.giftedSecondary)
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 24)
        }
    }

    private func paper(_ receipt: Receipt, firstName: String) -> some View {
        VStack(alignment: .leading, spacing: 18) {
            // Tag and the wordmark sit on the left; the title and details sit on the right.
            HStack(alignment: .top, spacing: 12) {
                VStack(spacing: 2) {
                    TagView(pose: .laughing, height: 64)
                    Text("Gifted")
                        .font(.giftedDisplay(15, weight: .bold))
                        .foregroundStyle(Palette.espresso)
                }
                VStack(alignment: .leading, spacing: 6) {
                    Text("Five picks for \(firstName)")
                        .font(.giftedDisplay(24, weight: .bold))
                        .foregroundStyle(Palette.espresso)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(detailLine(receipt))
                        .font(.giftedMono(12))
                        .foregroundStyle(Palette.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("NO. \(Fmt.receiptNumber(receipt.number)) · \(Fmt.dayAndDate(receipt.createdAt).uppercased())")
                        .font(.giftedMono(11, weight: .medium))
                        .foregroundStyle(Palette.muted)
                }
            }

            DashedRule()

            ForEach(Array(receipt.picks.enumerated()), id: \.element.id) { i, pick in
                PickLine(number: i + 1, pick: pick)
                if i < receipt.picks.count - 1 {
                    DashedRule(color: Palette.oat)
                }
            }

            DashedRule()

            VStack(spacing: 6) {
                totalLine("ITEMS", "\(receipt.picks.count)")
                totalLine("PRICE RANGE", Fmt.priceRange(receipt.lowTotal, receipt.highTotal))
                totalLine("BUDGET", Fmt.budget(receipt.request.budgetMax))
            }

            DashedRule()

            Text(receipt.thankYou)
                .font(.giftedMono(13))
                .foregroundStyle(Palette.espresso)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
        }
        .padding(.horizontal, 20)
        .padding(.top, 26)
        .padding(.bottom, 30)
        .background(Palette.paper, in: ReceiptShape())
        .shadow(color: Palette.espresso.opacity(0.08), radius: 8, y: 3)
    }

    private func detailLine(_ receipt: Receipt) -> String {
        var parts = [receipt.request.occasion]
        if let date = receipt.request.occasionDate { parts.append(date) }
        if !receipt.request.vibes.isEmpty { parts.append(receipt.request.vibes.joined(separator: ", ")) }
        parts.append(Fmt.budget(receipt.request.budgetMax))
        return parts.joined(separator: " · ")
    }

    private func totalLine(_ label: String, _ value: String) -> some View {
        HStack {
            Text(label)
            Spacer()
            Text(value)
        }
        .font(.giftedMono(13, weight: .medium))
        .foregroundStyle(Palette.espresso)
    }
}

/// One numbered gift on the receipt, with Order and Nearby.
private struct PickLine: View {
    @Environment(Router.self) private var router
    var number: Int
    var pick: GiftPick

    private var shoppingURL: URL? {
        var parts = URLComponents(string: "https://www.google.com/search")
        parts?.queryItems = [
            URLQueryItem(name: "tbm", value: "shop"),
            URLQueryItem(name: "q", value: pick.title),
        ]
        return parts?.url
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text(String(format: "%02d", number))
                    .font(.giftedMono(12, weight: .medium))
                    .foregroundStyle(Palette.deepPink)
                Text(pick.title)
                    .font(.giftedDisplay(18))
                    .foregroundStyle(Palette.espresso)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 8)
                Text(Fmt.priceRange(pick.priceLow, pick.priceHigh))
                    .font(.giftedMono(13, weight: .medium))
                    .foregroundStyle(Palette.espresso)
            }
            Text(pick.why)
                .font(.giftedText(14))
                .foregroundStyle(Palette.ink)
                .fixedSize(horizontal: false, vertical: true)
            if !pick.whereToLook.isEmpty {
                Text("Look at \(pick.whereToLook)")
                    .font(.giftedText(13))
                    .foregroundStyle(Palette.muted)
            }
            HStack(spacing: 8) {
                if let shoppingURL {
                    Link(destination: shoppingURL) {
                        smallLabel("Order", symbol: "bag")
                    }
                }
                Button {
                    router.showOnMap(pick.searchQuery)
                } label: {
                    smallLabel("Nearby", symbol: "mappin.and.ellipse")
                }
                .buttonStyle(.plain)
            }
            .padding(.top, 2)
        }
        .accessibilityElement(children: .contain)
    }

    private func smallLabel(_ text: String, symbol: String) -> some View {
        Label(text, systemImage: symbol)
            .font(.giftedMono(12, weight: .medium))
            .foregroundStyle(Palette.espresso)
            .padding(.horizontal, 12)
            .frame(height: 32)
            .background(Palette.kraft, in: TicketShape(notch: 4))
            .overlay(TicketShape(notch: 4).stroke(Palette.edge, lineWidth: 1))
    }
}
