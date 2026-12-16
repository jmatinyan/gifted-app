import SwiftUI

/// The bottom bar with Gift, Saved, Nearby and People. It shows on every screen.
struct NavBar: View {
    @Binding var selection: AppTab
    var onReselect: (AppTab) -> Void = { _ in }

    var body: some View {
        HStack(spacing: 0) {
            ForEach(AppTab.allCases, id: \.self) { tab in
                let isOn = tab == selection
                Button {
                    if isOn { onReselect(tab) } else { selection = tab }
                } label: {
                    VStack(spacing: 4) {
                        Image(systemName: tab.symbol)
                            .font(.system(size: 22, weight: isOn ? .semibold : .regular))
                            .frame(height: 26)
                        Text(tab.title)
                            .font(.giftedText(12, weight: isOn ? .semibold : .regular))
                        Capsule()
                            .fill(isOn ? Palette.pink : .clear)
                            .frame(width: 18, height: 3)
                    }
                    .foregroundStyle(isOn ? Palette.espresso : Palette.muted)
                    .frame(maxWidth: .infinity, minHeight: 56)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(tab.title)
                .accessibilityAddTraits(isOn ? .isSelected : [])
            }
        }
        .padding(.top, 8)
        .padding(.horizontal, 8)
        .background {
            Palette.paper
                .overlay(alignment: .top) { Rectangle().fill(Palette.twine).frame(height: 1) }
                .ignoresSafeArea(edges: .bottom)
        }
    }
}
