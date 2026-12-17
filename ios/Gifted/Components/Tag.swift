import SwiftUI

/// Tag, the gift-tag mascot. The drawings live in the asset catalog as vector images.
struct TagView: View {
    enum Pose: String {
        case smiling, laughing, waving
    }

    var pose: Pose = .smiling
    var height: CGFloat = 80

    var body: some View {
        Image("tag-\(pose.rawValue)")
            .resizable()
            .scaledToFit()
            .frame(height: height)
            .accessibilityLabel(L("Tag, the GIFTED mascot", "Тэг, талисман GIFTED"))
    }
}

/// The GIFTED wordmark with Tag beside it.
struct GiftedHeader: View {
    var pose: TagView.Pose = .smiling

    var body: some View {
        HStack(spacing: 8) {
            TagView(pose: pose, height: 44)
            Text("GIFTED")
                .font(.giftedDisplay(28, weight: .bold))
                .tracking(2)
                .foregroundStyle(Palette.espresso)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("GIFTED")
    }
}
