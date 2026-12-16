import SwiftUI

/// A strip of paper with a torn zigzag edge, like a printed receipt.
struct ReceiptShape: Shape {
    var tooth: CGFloat = 10
    var zigzagTop = true
    var zigzagBottom = true

    func path(in rect: CGRect) -> Path {
        var p = Path()
        let count = max(1, Int((rect.width / tooth).rounded()))
        let step = rect.width / CGFloat(count)
        let depth = tooth / 2

        if zigzagTop {
            p.move(to: CGPoint(x: rect.minX, y: rect.minY + depth))
            for i in 0..<count {
                let x = rect.minX + CGFloat(i) * step
                p.addLine(to: CGPoint(x: x + step / 2, y: rect.minY))
                p.addLine(to: CGPoint(x: x + step, y: rect.minY + depth))
            }
        } else {
            p.move(to: CGPoint(x: rect.minX, y: rect.minY))
            p.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        }

        if zigzagBottom {
            p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - depth))
            for i in 0..<count {
                let x = rect.maxX - CGFloat(i) * step
                p.addLine(to: CGPoint(x: x - step / 2, y: rect.maxY))
                p.addLine(to: CGPoint(x: x - step, y: rect.maxY - depth))
            }
        } else {
            p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
            p.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        }
        p.closeSubpath()
        return p
    }
}

/// A ticket stub: rounded corners with a half-circle bite out of each side.
struct TicketShape: Shape {
    var notch: CGFloat = 6
    var corner: CGFloat = 4

    func path(in r: CGRect) -> Path {
        var p = Path()
        let k: CGFloat = 0.5523 // makes two cubic curves into a close half circle
        p.move(to: CGPoint(x: r.minX + corner, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX - corner, y: r.minY))
        p.addArc(tangent1End: CGPoint(x: r.maxX, y: r.minY), tangent2End: CGPoint(x: r.maxX, y: r.minY + corner), radius: corner)
        p.addLine(to: CGPoint(x: r.maxX, y: r.midY - notch))
        p.addCurve(
            to: CGPoint(x: r.maxX - notch, y: r.midY),
            control1: CGPoint(x: r.maxX - notch * k, y: r.midY - notch),
            control2: CGPoint(x: r.maxX - notch, y: r.midY - notch * k)
        )
        p.addCurve(
            to: CGPoint(x: r.maxX, y: r.midY + notch),
            control1: CGPoint(x: r.maxX - notch, y: r.midY + notch * k),
            control2: CGPoint(x: r.maxX - notch * k, y: r.midY + notch)
        )
        p.addLine(to: CGPoint(x: r.maxX, y: r.maxY - corner))
        p.addArc(tangent1End: CGPoint(x: r.maxX, y: r.maxY), tangent2End: CGPoint(x: r.maxX - corner, y: r.maxY), radius: corner)
        p.addLine(to: CGPoint(x: r.minX + corner, y: r.maxY))
        p.addArc(tangent1End: CGPoint(x: r.minX, y: r.maxY), tangent2End: CGPoint(x: r.minX, y: r.maxY - corner), radius: corner)
        p.addLine(to: CGPoint(x: r.minX, y: r.midY + notch))
        p.addCurve(
            to: CGPoint(x: r.minX + notch, y: r.midY),
            control1: CGPoint(x: r.minX + notch * k, y: r.midY + notch),
            control2: CGPoint(x: r.minX + notch, y: r.midY + notch * k)
        )
        p.addCurve(
            to: CGPoint(x: r.minX, y: r.midY - notch),
            control1: CGPoint(x: r.minX + notch, y: r.midY - notch * k),
            control2: CGPoint(x: r.minX + notch * k, y: r.midY - notch)
        )
        p.addLine(to: CGPoint(x: r.minX, y: r.minY + corner))
        p.addArc(tangent1End: CGPoint(x: r.minX, y: r.minY), tangent2End: CGPoint(x: r.minX + corner, y: r.minY), radius: corner)
        p.closeSubpath()
        return p
    }
}

/// A straight line across the middle of its frame, for dashed rules.
struct HLine: Shape {
    func path(in r: CGRect) -> Path {
        Path { p in
            p.move(to: CGPoint(x: r.minX, y: r.midY))
            p.addLine(to: CGPoint(x: r.maxX, y: r.midY))
        }
    }
}

struct VLine: Shape {
    func path(in r: CGRect) -> Path {
        Path { p in
            p.move(to: CGPoint(x: r.midX, y: r.minY))
            p.addLine(to: CGPoint(x: r.midX, y: r.maxY))
        }
    }
}

struct DashedRule: View {
    var color: Color = Palette.stitch
    var body: some View {
        HLine()
            .stroke(color, style: StrokeStyle(lineWidth: 1.5, dash: [4, 4]))
            .frame(height: 1.5)
            .accessibilityHidden(true)
    }
}

/// Wraps its children onto new rows, for the relationship stubs.
struct FlowLayout: Layout {
    var spacing: CGFloat = 8
    var rowSpacing: CGFloat = 10

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowHeight: CGFloat = 0
        var widest: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x > 0 && x + size.width > maxWidth {
                y += rowHeight + rowSpacing
                x = 0
                rowHeight = 0
            }
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
            widest = max(widest, x - spacing)
        }
        return CGSize(width: proposal.width ?? widest, height: y + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        var y = bounds.minY
        var rowHeight: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x > bounds.minX && x + size.width > bounds.maxX {
                y += rowHeight + rowSpacing
                x = bounds.minX
                rowHeight = 0
            }
            view.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}
