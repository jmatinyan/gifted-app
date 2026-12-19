import SwiftUI

/// The sample receipt on the welcome page, tilted a little, with Tag peeking over the top.
struct WelcomeReceipt: View {
    private let lines: [(String, String)] = [
        ("Pour-over kit", "$38"),
        ("Trailing pothos", "$29"),
        ("Cedar candle", "$32"),
    ]

    var body: some View {
        VStack(spacing: 0) {
            Text("Gifted")
                .font(.giftedDisplay(30, weight: .bold))
                .foregroundStyle(Palette.espresso)
            Text("Gift receipt no. 0001")
                .font(.giftedMono(12))
                .foregroundStyle(Palette.ink)
                .padding(.top, 2)

            DashedRule().padding(.vertical, 12)

            VStack(spacing: 4) {
                ForEach(lines, id: \.0) { line in
                    HStack {
                        Text(line.0)
                        Spacer(minLength: 8)
                        Text(line.1)
                    }
                }
            }
            .font(.giftedMono(13))
            .foregroundStyle(Palette.espresso)

            DashedRule().padding(.vertical, 12)

            HStack {
                Text("For Julia")
                Spacer(minLength: 8)
                Text("Graduation")
            }
            .font(.giftedMono(13, weight: .medium))
            .foregroundStyle(Palette.espresso)

            Barcode()
                .frame(height: 34)
                .padding(.top, 14)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.8)
        .padding(.horizontal, 22)
        .padding(.top, 22)
        .padding(.bottom, 22)
        .frame(maxWidth: 260)
        .background(Palette.paper, in: ReceiptShape(tooth: 10, zigzagTop: false))
        .overlay(alignment: .topTrailing) {
            TagView(pose: .waving, height: 72)
                .rotationEffect(.degrees(4))
                .offset(x: -8, y: -64)
        }
        .rotationEffect(.degrees(-3))
        .shadow(color: Palette.espresso.opacity(0.12), radius: 12, y: 8)
        .padding(.top, 64)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("A sample gift receipt, with Tag waving hello")
    }
}

/// Black and white bars that look like a receipt's barcode.
private struct Barcode: View {
    private let pattern: [CGFloat] = [2, 1, 1, 2, 3, 1, 1, 1, 2, 2, 1, 3, 1, 1, 2, 1, 3, 2, 1, 1, 2, 1, 1, 3, 2, 1, 1, 2, 1, 2, 3, 1]

    var body: some View {
        Canvas { context, size in
            let total = pattern.reduce(0, +)
            let unit = size.width / total
            var x: CGFloat = 0
            for (index, width) in pattern.enumerated() {
                let w = width * unit
                if index.isMultiple(of: 2) {
                    context.fill(Path(CGRect(x: x, y: 0, width: w, height: size.height)), with: .color(Palette.espresso))
                }
                x += w
            }
        }
        .accessibilityHidden(true)
    }
}
