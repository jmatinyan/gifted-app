import SwiftUI

struct SavedView: View {
    @Environment(GiftedStore.self) private var store
    @Environment(Router.self) private var router

    var body: some View {
        // A List, so each receipt can be swiped left to delete.
        List {
            ScreenTitle(title: L("Saved", "Сохранено"), subtitle: L("Every receipt you kept.", "Все чеки, которые вы сохранили."))
                .padding(.bottom, 4)
                .plainRow(top: 16)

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
                .plainRow()
            } else {
                ForEach(store.savedReceipts) { receipt in
                    Button {
                        router.savedPath.append(receipt.id)
                    } label: {
                        ReceiptRow(receipt: receipt)
                    }
                    .buttonStyle(.plain)
                    .plainRow()
                    .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                        Button(role: .destructive) {
                            withAnimation { store.deleteReceipt(receipt.id) }
                        } label: {
                            Label(L("Delete", "Удалить"), systemImage: "trash")
                        }
                    }
                    .contextMenu {
                        Button(L("Remove from saved", "Убрать из сохранённых"), systemImage: "bookmark.slash") {
                            store.unsaveReceipt(receipt.id)
                        }
                        Button(L("Delete", "Удалить"), systemImage: "trash", role: .destructive) {
                            withAnimation { store.deleteReceipt(receipt.id) }
                        }
                    }
                }
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .toolbar(.hidden, for: .navigationBar)
        .giftedScreen()
    }
}

private extension View {
    /// A list row with no lines or gray fill, spaced like the rest of the app.
    func plainRow(top: CGFloat = 8) -> some View {
        self
            .listRowInsets(EdgeInsets(top: top, leading: 20, bottom: 8, trailing: 20))
            .listRowSeparator(.hidden)
            .listRowBackground(Color.clear)
    }
}
