import SwiftUI

enum AskField: Hashable { case name, other, details }

/// The form that becomes a gift request: who, age, occasion, vibe, budget and details.
struct AskView: View {
    @Environment(GiftedStore.self) private var store
    @Environment(Router.self) private var router
    @Environment(\.dismiss) private var dismiss

    let personID: UUID?
    @State private var form: AskForm
    @FocusState private var focused: AskField?

    init(personID: UUID?, occasion: String?) {
        self.personID = personID
        _form = State(initialValue: AskForm(occasion: occasion))
    }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 30) {
                    HStack(alignment: .top) {
                        ScreenTitle(title: "Tell me about them", subtitle: "The more you share, the better the picks.")
                        CloseButton { dismiss() }
                            .padding(.top, -6)
                            .padding(.trailing, -10)
                    }
                    NameSection(form: form, focused: $focused)
                        .id(AskField.name)
                    RelationshipSection(form: form)
                    AgeSection(form: form)
                    OccasionSection(form: form, focused: $focused)
                    VibeSection(form: form)
                    BudgetSection(form: form)
                    DetailsSection(form: form, focused: $focused)
                        .id(AskField.details)
                    PrintSection(form: form, action: printPicks)
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 16)
            }
            .scrollDismissesKeyboard(.immediately)
            // Keeps the box you're typing in above the keyboard, even as the details box grows.
            .onChange(of: focused) { _, field in
                guard let field else { return }
                Task {
                    // Waits for the keyboard to finish sliding up first.
                    try? await Task.sleep(for: .milliseconds(350))
                    withAnimation(.easeOut(duration: 0.25)) {
                        proxy.scrollTo(field, anchor: field == .details ? .bottom : .center)
                    }
                }
            }
            .onChange(of: form.details) { _, _ in
                if focused == .details { proxy.scrollTo(AskField.details, anchor: .bottom) }
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Done") { focused = nil }
                    .fontWeight(.semibold)
            }
        }
        .giftedScreen()
        .onAppear {
            if let person = store.person(personID) { form.prefill(from: person) }
        }
    }

    private func printPicks() {
        focused = nil
        guard let request = form.makeRequest() else { return }
        // Keep the receipt with the person if this came from their page or matches a saved name.
        let matched = personID ?? store.people.first(where: {
            $0.name.caseInsensitiveCompare(request.name) == .orderedSame
        })?.id
        router.startPrinting(request, personID: matched)
    }
}

// MARK: - Sections

/// A swatch heading, an optional note on the right, and the section's controls.
private struct AskSection<Content: View>: View {
    var title: String
    var swatch: Color
    var trailing: String?
    @ViewBuilder var content: () -> Content

    var body: some View {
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
}

private func stubNumbers(_ options: [String]) -> [String: String] {
    Dictionary(uniqueKeysWithValues: options.enumerated().map { ($1, String(format: "%02d", $0 + 1)) })
}

private struct NameSection: View {
    @Bindable var form: AskForm
    var focused: FocusState<AskField?>.Binding

    var body: some View {
        AskSection(title: "Who is it for?", swatch: Palette.swatchWho) {
            TextField("Their name", text: $form.name)
                .font(.giftedText(17))
                .foregroundStyle(Palette.espresso)
                .textContentType(.name)
                .textInputAutocapitalization(.words)
                .autocorrectionDisabled()
                .submitLabel(.done)
                .onSubmit { focused.wrappedValue = nil }
                .focused(focused, equals: .name)
                .padding(.horizontal, 14)
                .frame(height: 48)
                .background(Palette.paper, in: RoundedRectangle(cornerRadius: 10))
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(Palette.edge, lineWidth: 1))
        }
    }
}

private struct RelationshipSection: View {
    @Bindable var form: AskForm
    let numbers = stubNumbers(GiftOptions.relationships)

    var body: some View {
        AskSection(title: "Who they are to you", swatch: Palette.swatchRelationship) {
            MarqueeRows(rows: GiftOptions.relationships.rows(2), speeds: [12, -15]) { option in
                TicketStub(number: numbers[option], label: option, isOn: form.relationship == option)
                    .accessibilityLabel(option)
                    .accessibilityAddTraits(form.relationship == option ? .isSelected : [])
            } onTap: { option in
                form.relationship = form.relationship == option ? nil : option
            }
            .padding(.horizontal, -20)
        }
    }
}

private struct AgeSection: View {
    @Bindable var form: AskForm

    var body: some View {
        AskSection(title: "Their age", swatch: Palette.swatchAge, trailing: form.ageSet ? Fmt.age(Int(form.age)) : "Optional") {
            Slider(value: $form.age, in: 0...100, step: 1, onEditingChanged: { editing in
                if editing { form.ageSet = true }
            })
            .tint(Palette.espresso)
            .accessibilityValue(form.ageSet ? Fmt.age(Int(form.age)) : "Not set")
        }
    }
}

private struct OccasionSection: View {
    @Bindable var form: AskForm
    var focused: FocusState<AskField?>.Binding
    let numbers = stubNumbers(GiftOptions.occasions)

    var body: some View {
        AskSection(title: "Occasion", swatch: Palette.swatchOccasion) {
            MarqueeRows(rows: GiftOptions.occasions.rows(2), speeds: [-13, 16]) { option in
                TicketStub(number: numbers[option], label: option, isOn: form.occasion == option)
                    .accessibilityLabel(option)
                    .accessibilityAddTraits(form.occasion == option ? .isSelected : [])
            } onTap: { option in
                form.occasion = form.occasion == option ? nil : option
                if form.occasion == "Other" { focused.wrappedValue = .other }
            }
            .padding(.horizontal, -20)

            if form.occasion == "Other" {
                TextField("What's the occasion?", text: $form.otherOccasion)
                    .font(.giftedText(16))
                    .submitLabel(.done)
                    .onSubmit { focused.wrappedValue = nil }
                    .focused(focused, equals: .other)
                    .id(AskField.other)
                    .padding(.horizontal, 14)
                    .frame(height: 44)
                    .background(Palette.paper, in: RoundedRectangle(cornerRadius: 10))
                    .overlay(RoundedRectangle(cornerRadius: 10).stroke(Palette.edge, lineWidth: 1))
            }
            Toggle(isOn: $form.hasDate.animation()) {
                Text("Add the date")
                    .font(.giftedText(15))
                    .foregroundStyle(Palette.espresso)
            }
            .tint(Palette.pink)
            if form.hasDate {
                DatePicker("Date", selection: $form.date, displayedComponents: .date)
                    .font(.giftedText(15))
                    .foregroundStyle(Palette.espresso)
            }
        }
    }
}

private struct VibeSection: View {
    @Bindable var form: AskForm
    let numbers = stubNumbers(GiftOptions.vibes)

    var body: some View {
        AskSection(title: "Vibe", swatch: Palette.swatchVibe, trailing: "\(form.vibes.count) of \(GiftOptions.maxVibes)") {
            MarqueeRows(rows: GiftOptions.vibes.rows(3), speeds: [14, -11, 17]) { option in
                TicketStub(number: numbers[option], label: option, isOn: form.vibes.contains(option))
                    .accessibilityLabel(option)
                    .accessibilityAddTraits(form.vibes.contains(option) ? .isSelected : [])
            } onTap: { option in
                form.toggleVibe(option)
            }
            .padding(.horizontal, -20)
        }
    }
}

private struct BudgetSection: View {
    @Bindable var form: AskForm

    var body: some View {
        AskSection(title: "Budget", swatch: Palette.swatchBudget, trailing: Fmt.budget(Int(form.budget))) {
            Slider(value: $form.budget, in: GiftOptions.budgetRange, step: GiftOptions.budgetStep)
                .tint(Palette.espresso)
                .accessibilityValue(Fmt.budget(Int(form.budget)))
        }
    }
}

private struct DetailsSection: View {
    @Bindable var form: AskForm
    var focused: FocusState<AskField?>.Binding

    var body: some View {
        AskSection(title: "Details", swatch: Palette.swatchDetails, trailing: "Optional") {
            TextField("Hobbies, favorite colors, things they already have", text: $form.details, axis: .vertical)
                .lineLimit(3...6)
                .font(.giftedText(16))
                .focused(focused, equals: .details)
                .padding(14)
                .background(Palette.paper, in: RoundedRectangle(cornerRadius: 10))
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(Palette.stitch, style: StrokeStyle(lineWidth: 1, dash: [4, 3])))
                .onChange(of: form.details) { _, new in
                    if new.count > 600 { form.details = String(new.prefix(600)) }
                }
        }
    }
}

private struct PrintSection: View {
    var form: AskForm
    var action: () -> Void

    var body: some View {
        VStack(spacing: 8) {
            Button("Print my 5 picks", action: action)
                .buttonStyle(.giftedPrimary)
                .disabled(!form.canPrint)
                .opacity(form.canPrint ? 1 : 0.5)
            if !form.canPrint {
                Text(form.trimmedName.isEmpty ? "Add their name to print." : "Pick an occasion to print.")
                    .font(.giftedText(13))
                    .foregroundStyle(Palette.ink)
            }
        }
    }
}
