import SwiftUI

struct SavedView: View {
    @Environment(GiftedStore.self) private var store
    @Environment(Router.self) private var router

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                ScreenTitle(title: L("Saved", "Сохранено"), subtitle: L("Every receipt you kept.", "Все чеки, которые вы сохранили."))
                    .padding(.bottom, 4)

                if store.savedReceipts.isEmpty {
                    VStack(spacing: 14) {
                        TagView(pose: .smiling, height: 100)
                        Text(L("Saved receipts show up here.", "Здесь появятся сохранённые чеки."))
                            .font(.giftedText(16))
                            .foregroundStyle(Palette.espresso)
                        Button(L("Find a gift", "Найти подарок")) { router.startGift() }
                            .buttonStyle(.giftedPrimary)
                            .frame(maxWidth: 240)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.top, 40)
                } else {
                    ForEach(store.savedReceipts) { receipt in
                        NavigationLink(value: receipt.id) {
                            ReceiptRow(receipt: receipt)
                        }
                        .buttonStyle(.plain)
                        .contextMenu {
                            Button(L("Remove from saved", "Убрать из сохранённых"), systemImage: "bookmark.slash") {
                                store.unsaveReceipt(receipt.id)
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 16)
        }
        .toolbar(.hidden, for: .navigationBar)
        .giftedScreen()
    }
}
