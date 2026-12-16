import SwiftUI

/// The form that becomes a gift request: who, age, occasion, vibe, budget and details.
struct AskView: View {
    @Environment(GiftedStore.self) private var store
    @Environment(Router.self) private var router
    @Environment(\.dismiss) private var dismiss

    let personID: UUID?

    @State private var name = ""
    @State private var relationship: String?
    @State private var age = 30.0
    @State private var ageSet = false
    @State private var occasion: String?
    @State private var otherOccasion = ""
    @State private var hasDate = false
    @State private var date = Date.now
    @State private var vibes: [String] = []
    @State private var budget = Double(GiftOptions.defaultBudget)
    @State private var details = ""
    @FocusState private var focused: Field?

    private enum Field { case name, other, details }

    init(personID: UUID?, occasion: String?) {
        self.personID = personID
        _occasion = State(initialValue: occasion)
    }

    private var occasionText: String? {
        guard let occasion else { return nil }
        if occasion == "Other" {
            let typed = otherOccasion.trimmingCharacters(in: .whitespacesAndNewlines)
            return typed.isEmpty ? nil : typed
        }
        return occasion
    }

    private var trimmedName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var canPrint: Bool { !trimmedName.isEmpty && occasionText != nil }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 30) {
                HStack(alignment: .top) {
                    ScreenTitle(title: "Tell me about them", subtitle: "The more you share, the better the picks.")
                    CloseButton { dismiss() }
                        .padding(.top, -6)
                        .padding(.trailing, -10)
                }

                section(title: "Who is it for?", swatch: Palette.swatchWho) {
                    TextField("Their name", text: $name)
                        .font(.giftedText(17))
                        .foregroundStyle(Palette.espresso)
                        .textContentType(.name)
                        .submitLabel(.done)
                        .focused($focused, equals: .name)
                        .padding(.horizontal, 14)
                        .frame(height: 48)
                        .background(Palette.paper, in: RoundedRectangle(cornerRadius: 10))
                        .overlay(RoundedRectangle(cornerRadius: 10).stroke(Palette.edge, lineWidth: 1))
                }

                section(title: "Who they are to you", swatch: Palette.swatchRelationship) {
                    FlowLayout(spacing: 8, rowSpacing: 10) {
                        ForEach(Array(GiftOptions.relationships.enumerated()), id: \.element) { i, option in
                            TicketPill(number: stubNumber(i), label: option, isOn: relationship == option) {
                                relationship = relationship == option ? nil : option
                            }
                        }
                    }
                }

                section(title: "Their age", swatch: Palette.swatchAge, trailing: ageSet ? Fmt.age(Int(age)) : "Optional") {
                    Slider(value: $age, in: 0...100, step: 1, onEditingChanged: { editing in
                        if editing { ageSet = true }
                    })
                    .tint(Palette.espresso)
                    .accessibilityValue(ageSet ? Fmt.age(Int(age)) : "Not set")
                    HStack {
                        Text("Under 1")
                        Spacer()
                        Text("100+")
                    }
                    .font(.giftedMono(11))
                    .foregroundStyle(Palette.muted)
                }

                section(title: "Occasion", swatch: Palette.swatchOccasion) {
                    FlowLayout(spacing: 8, rowSpacing: 10) {
                        ForEach(Array(GiftOptions.occasions.enumerated()), id: \.element) { i, option in
                            TicketPill(number: stubNumber(i), label: option, isOn: occasion == option) {
                                occasion = occasion == option ? nil : option
                                if option == "Other" && occasion == "Other" { focused = .other }
                            }
                        }
                    }
                    if occasion == "Other" {
                        TextField("What's the occasion?", text: $otherOccasion)
                            .font(.giftedText(16))
                            .focused($focused, equals: .other)
                            .padding(.horizontal, 14)
                            .frame(height: 44)
                            .background(Palette.paper, in: RoundedRectangle(cornerRadius: 10))
                            .overlay(RoundedRectangle(cornerRadius: 10).stroke(Palette.edge, lineWidth: 1))
                    }
                    Toggle(isOn: $hasDate.animation()) {
                        Text("Add the date")
                            .font(.giftedText(15))
                            .foregroundStyle(Palette.espresso)
                    }
                    .tint(Palette.pink)
                    if hasDate {
                        DatePicker("Date", selection: $date, displayedComponents: .date)
                            .font(.giftedText(15))
                            .foregroundStyle(Palette.espresso)
                    }
                }

                section(
                    title: "Vibe",
                    swatch: Palette.swatchVibe,
                    trailing: "\(vibes.count) of \(GiftOptions.maxVibes)"
                ) {
                    vibeRow(GiftOptions.vibeRowOne, startAt: 0)
                    vibeRow(GiftOptions.vibeRowTwo, startAt: GiftOptions.vibeRowOne.count)
                }

                section(title: "Budget", swatch: Palette.swatchBudget, trailing: Fmt.budget(Int(budget))) {
                    Slider(value: $budget, in: GiftOptions.budgetRange, step: GiftOptions.budgetStep)
                        .tint(Palette.espresso)
                        .accessibilityValue(Fmt.budget(Int(budget)))
                    HStack {
                        Text("$10")
                        Spacer()
                        Text("$1,000+")
                    }
                    .font(.giftedMono(11))
                    .foregroundStyle(Palette.muted)
                }

                section(title: "Details", swatch: Palette.swatchDetails, trailing: "Optional") {
                    TextField(
                        "Hobbies, favorite colors, things they already have",
                        text: $details,
                        axis: .vertical
                    )
                    .lineLimit(3...6)
                    .font(.giftedText(16))
                    .focused($focused, equals: .details)
                    .padding(14)
                    .background(Palette.paper, in: RoundedRectangle(cornerRadius: 10))
                    .overlay(RoundedRectangle(cornerRadius: 10).stroke(Palette.stitch, style: StrokeStyle(lineWidth: 1, dash: [4, 3])))
                    .onChange(of: details) { _, new in
                        if new.count > 600 { details = String(new.prefix(600)) }
                    }
                }

                VStack(spacing: 8) {
                    Button("Print my 5 picks", action: printPicks)
                        .buttonStyle(.giftedPrimary)
                        .disabled(!canPrint)
                        .opacity(canPrint ? 1 : 0.5)
                    if !canPrint {
                        Text(trimmedName.isEmpty ? "Add their name to print." : "Pick an occasion to print.")
                            .font(.giftedText(13))
                            .foregroundStyle(Palette.ink)
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 16)
        }
        .scrollDismissesKeyboard(.interactively)
        .toolbar(.hidden, for: .navigationBar)
        .giftedScreen()
        .onAppear(perform: prefill)
    }

    // MARK: Pieces

    private func section<Content: View>(
        title: String,
        swatch: Color,
        trailing: String? = nil,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionLabel(title: title, swatch: swatch) {
                if let trailing {
                    Text(trailing)
                        .font(.giftedMono(13, weight: .medium))
                        .foregroundStyle(Palette.ink)
                }
            }
            content()
        }
    }

    private func vibeRow(_ options: [String], startAt: Int) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(Array(options.enumerated()), id: \.element) { i, option in
                    TicketPill(number: stubNumber(startAt + i), label: option, isOn: vibes.contains(option)) {
                        toggleVibe(option)
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 1)
        }
        .padding(.horizontal, -20)
    }

    private func stubNumber(_ index: Int) -> String {
        String(format: "%02d", index + 1)
    }

    // MARK: Actions

    /// Up to three vibes. Picking a fourth keeps the newest three.
    private func toggleVibe(_ option: String) {
        if let i = vibes.firstIndex(of: option) {
            vibes.remove(at: i)
        } else {
            vibes.append(option)
            if vibes.count > GiftOptions.maxVibes { vibes.removeFirst() }
        }
    }

    private func prefill() {
        guard let person = store.person(personID), name.isEmpty else { return }
        name = person.name
        relationship = person.relationship
        if let personAge = person.age {
            age = Double(personAge)
            ageSet = true
        }
        if occasion == nil, let saved = person.occasion {
            if GiftOptions.occasions.contains(saved) {
                occasion = saved
            } else {
                occasion = "Other"
                otherOccasion = saved
            }
        }
        if let next = person.nextDate() {
            hasDate = true
            date = next
        }
        if details.isEmpty { details = person.notes }
    }

    private func printPicks() {
        guard let occasionText else { return }
        focused = nil
        let trimmedDetails = details.trimmingCharacters(in: .whitespacesAndNewlines)
        let request = GiftRequest(
            name: trimmedName,
            relationship: relationship,
            age: ageSet ? Int(age) : nil,
            occasion: occasionText,
            occasionDate: hasDate ? date.formatted(.dateTime.month(.wide).day().year()) : nil,
            vibes: vibes,
            budgetMax: Int(budget),
            details: trimmedDetails.isEmpty ? nil : trimmedDetails
        )
        // Keep the receipt with the person if this came from their page or matches a saved name.
        let matched = personID ?? store.people.first(where: { $0.name.caseInsensitiveCompare(trimmedName) == .orderedSame })?.id
        router.startPrinting(request, personID: matched)
    }
}
