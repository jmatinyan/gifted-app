import SwiftUI

enum AskField: Hashable { case name, other, details }

/// The gift questions, one short step at a time: who, then the occasion,
/// then the vibe and budget. Each step fits on one screen on most phones
/// and scrolls on small ones.
struct AskView: View {
    @Environment(GiftedStore.self) private var store
    @Environment(Router.self) private var router
    @Environment(\.dismiss) private var dismiss

    let personID: UUID?
    @State private var form: AskForm
    @State private var step = 1
    @State private var showDetails = false
    @FocusState private var focused: AskField?

    private let stepCount = 3

    init(personID: UUID?, occasion: String?) {
        self.personID = personID
        _form = State(initialValue: AskForm(occasion: occasion))
    }

    var body: some View {
        VStack(spacing: 0) {
            StepHeader(step: step, count: stepCount, back: goBack)

            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 28) {
                        switch step {
                        case 1:
                            StepTitle(text: L("Who's the gift for?", "Для кого подарок?"))
                            NameSection(form: form, focused: $focused)
                                .id(AskField.name)
                            RelationshipSection(form: form)
                            AgeSection(form: form)
                        case 2:
                            StepTitle(text: L("What's the occasion?", "Какой повод?"))
                            OccasionSection(form: form, focused: $focused)
                        default:
                            StepTitle(text: L("Pick a vibe and a budget", "Выберите стиль и бюджет"))
                            VibeSection(form: form)
                            BudgetSection(form: form)
                            DetailsSection(form: form, isOpen: $showDetails, focused: $focused)
                                .id(AskField.details)
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 18)
                    .padding(.bottom, 24)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .id(step)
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

            StepFooter(
                title: step < stepCount ? L("Next", "Далее") : L("Print my 5 picks", "Напечатать 5 идей"),
                hint: hint,
                isEnabled: canContinue,
                action: goForward
            )
        }
        .toolbar(.hidden, for: .navigationBar)
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button(L("Done", "Готово")) { focused = nil }
                    .fontWeight(.semibold)
            }
        }
        .giftedScreen()
        .onAppear {
            router.isAsking = true
            if let person = store.person(personID) { form.prefill(from: person) }
            if !form.details.isEmpty { showDetails = true }
        }
        .onDisappear { router.isAsking = false }
    }

    // MARK: Steps

    private var canContinue: Bool {
        switch step {
        case 1: !form.trimmedName.isEmpty
        case 2: form.occasionText != nil
        default: form.canPrint
        }
    }

    /// Says what's missing, only when the button can't be pressed yet.
    private var hint: String? {
        guard !canContinue else { return nil }
        switch step {
        case 1:
            return L("Add their name to go on.", "Добавьте имя, чтобы продолжить.")
        case 2:
            return form.occasion == "Other"
                ? L("Type the occasion to go on.", "Напишите повод, чтобы продолжить.")
                : L("Pick an occasion to go on.", "Выберите повод, чтобы продолжить.")
        default:
            return form.trimmedName.isEmpty
                ? L("Add their name to print.", "Добавьте имя, чтобы напечатать.")
                : L("Pick an occasion to print.", "Выберите повод, чтобы напечатать.")
        }
    }

    private func goForward() {
        focused = nil
        if step < stepCount {
            withAnimation(.easeOut(duration: 0.2)) { step += 1 }
        } else {
            printPicks()
        }
    }

    private func goBack() {
        focused = nil
        if step > 1 {
            withAnimation(.easeOut(duration: 0.2)) { step -= 1 }
        } else {
            dismiss()
        }
    }

    private func printPicks() {
        guard let request = form.makeRequest() else { return }
        // Keep the receipt with the person if this came from their page or matches a saved name.
        let matched = personID ?? store.people.first(where: {
            $0.name.caseInsensitiveCompare(request.name) == .orderedSame
        })?.id
        router.startPrinting(request, personID: matched)
    }
}

// MARK: - Header and footer

/// Back, "Step 1 of 3", and a bar that fills as you go.
private struct StepHeader: View {
    var step: Int
    var count: Int
    var back: () -> Void

    var body: some View {
        VStack(spacing: 6) {
            ZStack {
                Text(L("Step \(step) of \(count)", "Шаг \(step) из \(count)"))
                    .font(.giftedMono(13))
                    .foregroundStyle(Palette.ink)
                HStack {
                    Button(action: back) {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundStyle(Palette.espresso)
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .padding(.leading, -12)
                    .accessibilityLabel(L("Back", "Назад"))
                    Spacer()
                }
            }
            HStack(spacing: 6) {
                ForEach(1...count, id: \.self) { index in
                    Capsule()
                        .fill(index <= step ? Palette.espresso : Palette.edge.opacity(0.6))
                        .frame(height: 4)
                }
            }
            .accessibilityHidden(true)
        }
        .padding(.horizontal, 20)
        .padding(.top, 4)
    }
}

private struct StepTitle: View {
    var text: String

    var body: some View {
        Text(text)
            .font(.giftedDisplay(23, weight: .bold))
            .foregroundStyle(Palette.espresso)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
    }
}

/// The one button at the bottom: Next, then Print on the last step.
private struct StepFooter: View {
    var title: String
    var hint: String?
    var isEnabled: Bool
    var action: () -> Void

    var body: some View {
        VStack(spacing: 8) {
            Button(title, action: action)
                .buttonStyle(.giftedPrimary)
                .disabled(!isEnabled)
                .opacity(isEnabled ? 1 : 0.5)
            if let hint {
                Text(hint)
                    .font(.giftedText(13))
                    .foregroundStyle(Palette.ink)
                    .multilineTextAlignment(.center)
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .background(alignment: .top) {
            Rectangle().fill(Palette.edge.opacity(0.4)).frame(height: 1)
        }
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

/// Choices that sit still and wrap onto as many rows as the phone needs.
private struct ChoiceStubs: View {
    var options: [String]
    var isOn: (String) -> Bool
    var pick: (String) -> Void

    var body: some View {
        FlowLayout(spacing: 10, rowSpacing: 10) {
            ForEach(options, id: \.self) { option in
                Button {
                    pick(option)
                } label: {
                    TicketStub(number: nil, label: Words.show(option), isOn: isOn(option))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Words.show(option))
                .accessibilityAddTraits(isOn(option) ? .isSelected : [])
            }
        }
    }
}

private struct NameSection: View {
    @Bindable var form: AskForm
    var focused: FocusState<AskField?>.Binding

    var body: some View {
        AskSection(title: L("Their name", "Имя"), swatch: Palette.swatchWho) {
            TextField(L("Their name", "Имя"), text: $form.name)
                .font(.giftedText(17))
                .foregroundStyle(Palette.espresso)
                .textContentType(.name)
                .textInputAutocapitalization(.words)
                .autocorrectionDisabled()
                .submitLabel(.done)
                .onSubmit { focused.wrappedValue = nil }
                .focused(focused, equals: .name)
                .padding(.horizontal, 14)
                .frame(minHeight: 48)
                .background(Palette.paper, in: RoundedRectangle(cornerRadius: 10))
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(Palette.edge, lineWidth: 1))
        }
    }
}

private struct RelationshipSection: View {
    @Bindable var form: AskForm

    var body: some View {
        AskSection(title: L("Who they are to you", "Кем приходится вам"), swatch: Palette.swatchRelationship) {
            ChoiceStubs(options: GiftOptions.relationships, isOn: { form.relationship == $0 }) { option in
                form.relationship = form.relationship == option ? nil : option
            }
        }
    }
}

private struct AgeSection: View {
    @Bindable var form: AskForm

    var body: some View {
        AskSection(title: L("Their age", "Возраст"), swatch: Palette.swatchAge, trailing: form.ageSet ? Fmt.age(Int(form.age)) : L("Optional", "По желанию")) {
            Slider(value: $form.age, in: 0...100, step: 1, onEditingChanged: { editing in
                if editing { form.ageSet = true }
            })
            .tint(Palette.espresso)
            .accessibilityValue(form.ageSet ? Fmt.age(Int(form.age)) : L("Not set", "Не выбрано"))
        }
    }
}

private struct OccasionSection: View {
    @Bindable var form: AskForm
    var focused: FocusState<AskField?>.Binding

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            ChoiceStubs(options: GiftOptions.occasions, isOn: { form.occasion == $0 }) { option in
                form.occasion = form.occasion == option ? nil : option
                if form.occasion == "Other" { focused.wrappedValue = .other }
            }

            if form.occasion == "Other" {
                // Empty on purpose: picking Other already says what goes here.
                TextField("", text: $form.otherOccasion)
                    .font(.giftedText(16))
                    .submitLabel(.done)
                    .onSubmit { focused.wrappedValue = nil }
                    .focused(focused, equals: .other)
                    .id(AskField.other)
                    .accessibilityLabel(L("Other occasion", "Другой повод"))
                    .padding(.horizontal, 14)
                    .frame(minHeight: 48)
                    .background(Palette.paper, in: RoundedRectangle(cornerRadius: 10))
                    .overlay(RoundedRectangle(cornerRadius: 10).stroke(Palette.edge, lineWidth: 1))
            }

            VStack(alignment: .leading, spacing: 8) {
                DashedRule()
                Toggle(isOn: $form.hasDate.animation()) {
                    Text(L("Add the date", "Добавить дату"))
                        .font(.giftedText(16))
                        .foregroundStyle(Palette.espresso)
                }
                .tint(Palette.pink)
                .frame(minHeight: 44)
                if form.hasDate {
                    DatePicker(L("Date", "Дата"), selection: $form.date, displayedComponents: .date)
                        .font(.giftedText(15))
                        .foregroundStyle(Palette.espresso)
                }
            }
        }
    }
}

private struct VibeSection: View {
    @Bindable var form: AskForm

    var body: some View {
        AskSection(title: L("Vibe", "Стиль"), swatch: Palette.swatchVibe, trailing: L("\(form.vibes.count) of \(GiftOptions.maxVibes)", "\(form.vibes.count) из \(GiftOptions.maxVibes)")) {
            ChoiceStubs(options: GiftOptions.vibes, isOn: { form.vibes.contains($0) }) { option in
                form.toggleVibe(option)
            }
        }
    }
}

private struct BudgetSection: View {
    @Bindable var form: AskForm

    var body: some View {
        AskSection(title: L("Budget", "Бюджет"), swatch: Palette.swatchBudget, trailing: Fmt.budget(Int(form.budget))) {
            Slider(value: $form.budget, in: GiftOptions.budgetRange, step: GiftOptions.budgetStep)
                .tint(Palette.espresso)
                .accessibilityValue(Fmt.budget(Int(form.budget)))
        }
    }
}

/// Tucked away until you tap "Add more details".
private struct DetailsSection: View {
    @Bindable var form: AskForm
    @Binding var isOpen: Bool
    var focused: FocusState<AskField?>.Binding

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            DashedRule()
            Button {
                withAnimation(.easeOut(duration: 0.2)) { isOpen.toggle() }
                if isOpen { focused.wrappedValue = .details }
            } label: {
                HStack {
                    Text(L("Add more details", "Добавить детали"))
                        .font(.giftedText(16))
                        .foregroundStyle(Palette.espresso)
                    Spacer()
                    Text(isOpen ? L("Hide", "Скрыть") : L("Optional", "По желанию"))
                        .font(.giftedMono(13))
                        .foregroundStyle(Palette.ink)
                }
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(isOpen ? .isSelected : [])

            if isOpen {
                TextField(L("What do they love? Anything they've wanted lately?", "Что они любят? Чего им давно хотелось?"), text: $form.details, axis: .vertical)
                    .lineLimit(3...6)
                    .font(.giftedText(16))
                    .focused(focused, equals: .details)
                    .padding(14)
                    .background(Palette.paper, in: RoundedRectangle(cornerRadius: 10))
                    .overlay(RoundedRectangle(cornerRadius: 10).stroke(Palette.edge, lineWidth: 1))
                    .onChange(of: form.details) { _, new in
                        if new.count > 600 { form.details = String(new.prefix(600)) }
                    }
            }
        }
    }
}
