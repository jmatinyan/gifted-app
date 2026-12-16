import SwiftUI

struct SavedView: View {
    @Environment(GiftedStore.self) private var store
    @Environment(Router.self) private var router

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                ScreenTitle(title: "Saved", subtitle: "Every receipt you kept.")
                    .padding(.bottom, 4)

                if store.savedReceipts.isEmpty {
                    VStack(spacing: 14) {
                        TagView(pose: .smiling, height: 100)
                        Text("Saved receipts show up here.")
                            .font(.giftedText(16))
                            .foregroundStyle(Palette.espresso)
                        Button("Find a gift") { router.startGift() }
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
                            Button("Remove from saved", systemImage: "bookmark.slash") {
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
