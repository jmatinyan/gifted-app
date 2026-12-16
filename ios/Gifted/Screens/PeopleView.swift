import SwiftUI

/// Everyone the user buys for, grouped by the month of their next date.
struct PeopleView: View {
    @Environment(GiftedStore.self) private var store
    @State private var adding = false

    private struct MonthGroup: Identifiable {
        var id: String { title }
        var title: String
        var people: [(person: Person, days: Int?)]
    }

    private var groups: [MonthGroup] {
        let dated = store.people
            .compactMap { p -> (Person, Date, Int)? in
                guard let next = p.nextDate(), let days = p.daysUntil() else { return nil }
                return (p, next, days)
            }
            .sorted { $0.1 < $1.1 }

        var result: [MonthGroup] = []
        for (person, next, days) in dated {
            let title = next.formatted(.dateTime.month(.wide).year())
            if let last = result.indices.last, result[last].title == title {
                result[last].people.append((person: person, days: Optional(days)))
            } else {
                result.append(MonthGroup(title: title, people: [(person: person, days: Optional(days))]))
            }
        }

        let undated = store.people.filter { $0.nextDate() == nil }
        if !undated.isEmpty {
            result.append(MonthGroup(title: "No date yet", people: undated.map { (person: $0, days: Int?.none) }))
        }
        return result
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                HStack(alignment: .top) {
                    ScreenTitle(title: "People", subtitle: "Birthdays and big days, in order.")
                    Button {
                        adding = true
                    } label: {
                        Image(systemName: "plus")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(Palette.espresso)
                            .frame(width: 40, height: 40)
                            .background(Palette.pink, in: Circle())
                    }
                    .accessibilityLabel("Add someone")
                }

                if store.people.isEmpty {
                    VStack(spacing: 14) {
                        TagView(pose: .waving, height: 110)
                        Text("Add the people you buy for, and I'll remind you before their big days.")
                            .font(.giftedText(16))
                            .foregroundStyle(Palette.espresso)
                            .multilineTextAlignment(.center)
                        Button("Add someone") { adding = true }
                            .buttonStyle(.giftedPrimary)
                            .frame(maxWidth: 240)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.top, 30)
                }

                ForEach(groups) { group in
                    VStack(alignment: .leading, spacing: 10) {
                        Text(group.title.uppercased())
                            .font(.giftedMono(12, weight: .semibold))
                            .foregroundStyle(Palette.ink)
                        ForEach(group.people, id: \.person.id) { item in
                            NavigationLink(value: PeopleRoute.person(item.person.id)) {
                                PersonRow(person: item.person, days: item.days)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 16)
        }
        .toolbar(.hidden, for: .navigationBar)
        .giftedScreen()
        .sheet(isPresented: $adding) {
            PersonEditor(person: Person(name: ""))
        }
    }
}

private struct PersonRow: View {
    var person: Person
    var days: Int?

    var body: some View {
        PaperCard {
            HStack(spacing: 12) {
                Avatar(person: person, size: 44)
                VStack(alignment: .leading, spacing: 2) {
                    Text(person.name)
                        .font(.giftedText(16, weight: .semibold))
                    Text([person.relationship, person.occasion].compactMap { $0 }.joined(separator: " · "))
                        .font(.giftedText(13))
                        .foregroundStyle(Palette.ink)
                }
                Spacer()
                if let days {
                    VStack(alignment: .trailing, spacing: 2) {
                        Text(Fmt.days(days))
                            .font(.giftedMono(13, weight: .medium))
                            .foregroundStyle(days <= 7 ? Palette.deepPink : Palette.espresso)
                        if let next = person.nextDate(), days > 1 {
                            Text(Fmt.monthDay(next))
                                .font(.giftedMono(11))
                                .foregroundStyle(Palette.muted)
                        }
                    }
                }
            }
            .foregroundStyle(Palette.espresso)
        }
    }
}

/// One person's page: their details, a button to find a gift, and their saved receipts.
struct PersonView: View {
    @Environment(GiftedStore.self) private var store
    @Environment(Router.self) private var router
    @Environment(\.dismiss) private var dismiss
    let personID: UUID
    @State private var editing = false
    @State private var confirmDelete = false

    var body: some View {
        Group {
            if let person = store.person(personID) {
                content(person)
            } else {
                Color.clear.onAppear { dismiss() }
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .giftedScreen()
    }

    private func content(_ person: Person) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                HStack(spacing: 16) {
                    Avatar(person: person, size: 72)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(person.name)
                            .font(.giftedDisplay(28, weight: .bold))
                        Text(summary(person))
                            .font(.giftedText(14))
                            .foregroundStyle(Palette.ink)
                    }
                    .foregroundStyle(Palette.espresso)
                }

                if let days = person.daysUntil(), let next = person.nextDate() {
                    PaperCard {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(person.occasion ?? "Big day")
                                    .font(.giftedDisplay(17))
                                Text(Fmt.dayAndDate(next))
                                    .font(.giftedMono(12))
                                    .foregroundStyle(Palette.ink)
                            }
                            Spacer()
                            Text(Fmt.days(days))
                                .font(.giftedMono(15, weight: .semibold))
                                .foregroundStyle(days <= 7 ? Palette.deepPink : Palette.espresso)
                        }
                        .foregroundStyle(Palette.espresso)
                    }
                }

                if !person.notes.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        SectionLabel(title: "Notes", swatch: Palette.swatchDetails)
                        Text(person.notes)
                            .font(.giftedText(15))
                            .foregroundStyle(Palette.espresso)
                    }
                }

                Button("Find a gift for \(person.firstName)") {
                    router.startGift(personID: person.id, occasion: person.occasion)
                }
                .buttonStyle(.giftedPrimary)

                let receipts = store.receipts(for: person)
                VStack(alignment: .leading, spacing: 10) {
                    SectionLabel(title: "Saved receipts", swatch: Palette.swatchBudget)
                    if receipts.isEmpty {
                        Text("Receipts you save for \(person.firstName) show up here.")
                            .font(.giftedText(14))
                            .foregroundStyle(Palette.ink)
                    }
                    ForEach(receipts) { receipt in
                        NavigationLink(value: PeopleRoute.receipt(receipt.id)) {
                            ReceiptRow(receipt: receipt)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 16)
        }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button("Edit", systemImage: "pencil") { editing = true }
                    Button("Delete", systemImage: "trash", role: .destructive) { confirmDelete = true }
                } label: {
                    Image(systemName: "ellipsis.circle")
                        .foregroundStyle(Palette.espresso)
                }
                .accessibilityLabel("More")
            }
        }
        .sheet(isPresented: $editing) {
            PersonEditor(person: person)
        }
        .confirmationDialog("Delete \(person.name)?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Delete", role: .destructive) {
                store.deletePerson(person.id)
                dismiss()
            }
        } message: {
            Text("Their saved receipts stay in Saved.")
        }
    }

    private func summary(_ person: Person) -> String {
        var parts: [String] = []
        if let relationship = person.relationship { parts.append(relationship) }
        if let age = person.age { parts.append(Fmt.age(age)) }
        return parts.isEmpty ? "Tap ••• to add details" : parts.joined(separator: " · ")
    }
}

/// Add or change a person.
struct PersonEditor: View {
    @Environment(GiftedStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    @State private var draft: Person
    @State private var hasDate: Bool
    @State private var date: Date
    @State private var ageText: String
    private let isNew: Bool

    init(person: Person) {
        isNew = person.name.isEmpty
        _draft = State(initialValue: person)
        _hasDate = State(initialValue: person.date != nil)
        _date = State(initialValue: person.date ?? .now)
        _ageText = State(initialValue: person.age.map(String.init) ?? "")
    }

    private var canSave: Bool { !draft.name.trimmingCharacters(in: .whitespaces).isEmpty }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Their name", text: $draft.name)
                        .textContentType(.name)
                    Picker("Who they are to you", selection: $draft.relationship) {
                        Text("Not set").tag(String?.none)
                        ForEach(GiftOptions.relationships, id: \.self) { Text($0).tag(String?.some($0)) }
                    }
                    TextField("Age (optional)", text: $ageText)
                        .keyboardType(.numberPad)
                }
                Section("Their big day") {
                    Picker("Occasion", selection: $draft.occasion) {
                        Text("Not set").tag(String?.none)
                        ForEach(GiftOptions.occasions.filter { $0 != "Other" }, id: \.self) { Text($0).tag(String?.some($0)) }
                    }
                    Toggle("Add the date", isOn: $hasDate.animation())
                    if hasDate {
                        DatePicker("Date", selection: $date, displayedComponents: .date)
                        Toggle("Every year", isOn: $draft.repeatsYearly)
                    }
                }
                Section("Notes") {
                    TextField("Likes, sizes, things they already have", text: $draft.notes, axis: .vertical)
                        .lineLimit(3...8)
                }
            }
            .scrollContentBackground(.hidden)
            .background(Palette.kraft)
            .tint(Palette.espresso)
            .navigationTitle(isNew ? "Add someone" : "Edit \(draft.firstName)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save)
                        .fontWeight(.semibold)
                        .disabled(!canSave)
                }
            }
        }
    }

    private func save() {
        var person = draft
        person.name = person.name.trimmingCharacters(in: .whitespaces)
        person.date = hasDate ? date : nil
        person.age = Int(ageText.trimmingCharacters(in: .whitespaces)).map { min(max($0, 0), 120) }
        store.upsertPerson(person)
        dismiss()
    }
}
