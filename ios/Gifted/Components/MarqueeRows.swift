import SwiftUI

/// Rows of choices that drift sideways on their own and loop forever.
/// Each row drifts at its own pace and direction. Dragging sideways on any row
/// moves every row together, and the drift picks up again when you let go.
struct MarqueeRows<Item: Hashable, Cell: View>: View {
    let rows: [[Item]]
    /// Points per second for each row. A minus sign drifts to the left.
    let speeds: [CGFloat]
    let spacing: CGFloat
    let rowSpacing: CGFloat
    let rowHeight: CGFloat
    let cell: (Item) -> Cell
    let onTap: (Item) -> Void

    init(
        rows: [[Item]],
        speeds: [CGFloat] = [14, -11, 17],
        spacing: CGFloat = 8,
        rowSpacing: CGFloat = 10,
        rowHeight: CGFloat = 40,
        @ViewBuilder cell: @escaping (Item) -> Cell,
        onTap: @escaping (Item) -> Void
    ) {
        self.rows = rows
        self.speeds = speeds
        self.spacing = spacing
        self.rowSpacing = rowSpacing
        self.rowHeight = rowHeight
        self.cell = cell
        self.onTap = onTap
    }

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isActiveTab) private var isActiveTab
    @State private var isOnScreen = true

    @State private var start = Date.now
    @State private var pausedTotal: TimeInterval = 0
    @State private var pausedSince: Date?
    @State private var dragOffset: CGFloat = 0
    @State private var liveDrag: CGFloat = 0
    @State private var axis: Axis?
    @State private var isDragging = false
    @State private var widths: [Int: CGFloat] = [:]
    @State private var keyboard = KeyboardObserver()
    @GestureState private var touching = false

    /// The rows hold still while you drag them and while the keyboard is up,
    /// so typing never has to share the phone with the moving rows. They also
    /// rest while another tab or screen is in front, since nobody can see them.
    private var isHeld: Bool { isDragging || keyboard.isVisible || !isActiveTab || !isOnScreen }

    /// Copies of each row laid end to end, so there is never a gap on screen.
    private let copies = 3

    var body: some View {
        // Each frame only moves the rows. The stubs inside them are drawn once and
        // reused, which keeps the phone from redrawing every stub many times a second.
        TimelineView(.animation(minimumInterval: 1.0 / 60, paused: reduceMotion || pausedSince != nil)) { context in
            let time = self.elapsed(at: context.date)
            VStack(spacing: rowSpacing) {
                ForEach(rows.indices, id: \.self) { index in
                    row(index, shift: drift(index) * time + phase(index) + dragOffset + liveDrag)
                }
            }
        }
        .simultaneousGesture(drag)
        .onAppear { isOnScreen = true }
        .onDisappear { isOnScreen = false }
        .onChange(of: touching) { _, isTouching in
            if !isTouching { finishDrag() }
        }
        .onChange(of: isHeld) { _, held in
            if held {
                pausedSince = pausedSince ?? .now
            } else if let since = pausedSince {
                pausedTotal += Date.now.timeIntervalSince(since)
                pausedSince = nil
            }
        }
    }

    // MARK: Rows

    private func row(_ index: Int, shift: CGFloat) -> some View {
        let width = widths[index] ?? 0
        let x = width > 0 ? -width + positiveRemainder(shift, width) : 0
        // The row's own size comes from this clear strip, so the long line of copies
        // in the overlay never makes the screen wider than the phone.
        return Color.clear
            .frame(maxWidth: .infinity)
            .frame(height: rowHeight + 2)
            .contentShape(Rectangle())
            .overlay(alignment: .leading) {
                HStack(spacing: 0) {
                    ForEach(0..<copies, id: \.self) { copy in
                        MarqueeStrip(items: rows[index], spacing: spacing, cell: cell, onTap: onTap)
                            .equatable()
                            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { newWidth in
                                if copy == 1 { widths[index] = newWidth }
                            }
                            // VoiceOver reads one copy of each row.
                            .accessibilityHidden(copy != 1)
                    }
                }
                .fixedSize()
                .offset(x: x)
                .transaction { $0.animation = nil }
            }
            .clipped()
    }

    // MARK: Motion

    private func drift(_ index: Int) -> CGFloat {
        reduceMotion ? 0 : speeds[index % speeds.count]
    }

    /// Starts each row at a different spot so the rows don't line up.
    private func phase(_ index: Int) -> CGFloat {
        CGFloat(index) * -47
    }

    private func elapsed(at date: Date) -> TimeInterval {
        let now = pausedSince ?? date
        return max(0, now.timeIntervalSince(start) - pausedTotal)
    }

    private var drag: some Gesture {
        DragGesture(minimumDistance: 8)
            .updating($touching) { _, state, _ in state = true }
            .onChanged { value in
                if axis == nil {
                    let sideways = abs(value.translation.width) > abs(value.translation.height)
                    axis = sideways ? .horizontal : .vertical
                    if sideways { isDragging = true }
                }
                guard axis == .horizontal else { return }
                liveDrag = value.translation.width
            }
            .onEnded { value in
                if axis == .horizontal { liveDrag = value.translation.width }
                finishDrag()
            }
    }

    /// Keeps where the drag left the rows and lets them drift again.
    private func finishDrag() {
        dragOffset += liveDrag
        liveDrag = 0
        isDragging = false
        axis = nil
    }

    private func positiveRemainder(_ value: CGFloat, _ divisor: CGFloat) -> CGFloat {
        let r = value.truncatingRemainder(dividingBy: divisor)
        return r < 0 ? r + divisor : r
    }
}

/// One row of stubs. It only redraws when its own items change or when what a
/// stub shows changes (like being picked), never just because the row moved.
private struct MarqueeStrip<Item: Hashable, Cell: View>: View, Equatable {
    let items: [Item]
    let spacing: CGFloat
    let cell: (Item) -> Cell
    let onTap: (Item) -> Void

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.items == rhs.items && lhs.spacing == rhs.spacing
    }

    var body: some View {
        HStack(spacing: spacing) {
            ForEach(items, id: \.self) { item in
                cell(item)
                    .onTapGesture { onTap(item) }
                    .accessibilityAddTraits(.isButton)
            }
        }
        .padding(.trailing, spacing)
    }
}

extension Array {
    /// Splits the list into a number of rows of near-equal length, in order.
    func rows(_ count: Int) -> [[Element]] {
        guard count > 0, !isEmpty else { return [self] }
        let size = Int((Double(self.count) / Double(count)).rounded(.up))
        return stride(from: 0, to: self.count, by: size).map { Array(self[$0..<Swift.min($0 + size, self.count)]) }
    }
}
