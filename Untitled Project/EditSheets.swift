import SwiftUI
import CoreLocation

// Forms the user fills in to add or edit their own data. Each one writes through `DataManager`.

// MARK: - Shared Form Chrome

/// Dark sheet with a title, Cancel button, scrolling fields, and a pinned save button.
struct FormSheet<Content: View>: View {
    let title: String
    var saveTitle = "Save"
    let canSave: Bool
    let isSaving: Bool
    let onSave: () -> Void
    @ViewBuilder let content: Content

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    content
                }
                .padding(24)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(Theme.darkBackground.ignoresSafeArea())
            .safeAreaInset(edge: .bottom) {
                PrimaryButton(title: saveTitle, style: .blue, isEnabled: canSave, isLoading: isSaving, action: onSave)
                    .padding(.horizontal, 24)
                    .padding(.vertical, 12)
                    .background(Theme.darkBackground)
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") { dismiss() }
                        .foregroundStyle(Theme.blue)
                }
            }
            .toolbarBackground(Theme.darkBackground, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
        }
        .preferredColorScheme(.dark)
    }
}

/// Dollar input that groups thousands and caps at two decimals while typing.
struct MoneyField: View {
    @Binding var text: String
    var prompt = "0.00"

    var body: some View {
        HStack(spacing: 6) {
            Text("$")

            TextField("", text: $text, prompt: Text(prompt).foregroundStyle(Theme.darkTextSecondary))
                .keyboardType(.decimalPad)
                .onChange(of: text) { _, newValue in
                    let cleaned = Money.formatWhileTyping(newValue)
                    if cleaned != newValue {
                        text = cleaned
                    }
                }
        }
        .font(.system(size: 16))
        .foregroundStyle(Theme.white)
        .padding(.horizontal, 16)
        .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
        .background(Theme.darkSurface, in: RoundedRectangle(cornerRadius: 10))
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .stroke(Theme.darkBorder, lineWidth: 1)
        )
    }
}

/// Input-styled drop-down.
struct MenuField<Option: Hashable>: View {
    let options: [Option]
    @Binding var selection: Option
    let label: (Option) -> String

    var body: some View {
        Menu {
            ForEach(options, id: \.self) { option in
                Button(label(option)) { selection = option }
            }
        } label: {
            HStack {
                Text(label(selection))
                Spacer()
                Image(systemName: "chevron.down")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Theme.darkTextSecondary)
            }
            .inputField()
        }
    }
}

private func dollars(from text: String) -> Double {
    Double(Money.cents(fromDollars: text)) / 100
}

// MARK: - Add Bill

struct AddBillSheet: View {
    @EnvironmentObject private var data: DataManager
    @Environment(\.dismiss) private var dismiss

    @State private var name = ""
    @State private var amountText = ""
    @State private var dueDate = Date()
    @State private var isRecurring = true
    @State private var category = "Other"
    @State private var isSaving = false

    private var categoryOptions: [String] {
        data.categories.map(\.name) + ["Other"]
    }

    private var canSave: Bool {
        !name.trimmingCharacters(in: .whitespaces).isEmpty && Money.cents(fromDollars: amountText) > 0
    }

    var body: some View {
        FormSheet(title: "Add bill", saveTitle: "Add bill", canSave: canSave, isSaving: isSaving, onSave: save) {
            field("Bill name") {
                TextField("", text: $name, prompt: Text("Electric bill").foregroundStyle(Theme.darkTextSecondary))
                    .inputField()
            }

            field("Amount") {
                MoneyField(text: $amountText, prompt: "86.00")
            }

            field("Due date") {
                DatePicker("", selection: $dueDate, displayedComponents: .date)
                    .labelsHidden()
                    .datePickerStyle(.compact)
                    .tint(Theme.blue)
                    .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
                    .padding(.horizontal, 16)
                    .background(Theme.darkSurface, in: RoundedRectangle(cornerRadius: 10))
                    .overlay(RoundedRectangle(cornerRadius: 10).stroke(Theme.darkBorder, lineWidth: 1))
            }

            field("Category") {
                MenuField(options: categoryOptions, selection: $category) { $0 }
            }

            Toggle(isOn: $isRecurring) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Repeats monthly")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(Theme.white)
                    Text("A new bill is scheduled when you mark this one paid.")
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.darkTextSecondary)
                }
            }
            .tint(Theme.blue)
            .padding(16)
            .darkCard()
        }
        .onAppear {
            if let utilities = data.categories.first(where: { $0.name.localizedCaseInsensitiveContains("utilit") }) {
                category = utilities.name
            } else if let first = data.categories.first {
                category = first.name
            }
        }
    }

    private func save() {
        guard canSave else { return }
        isSaving = true
        Task {
            await data.addBill(
                name: name,
                amount: dollars(from: amountText),
                dueDate: dueDate,
                isRecurring: isRecurring,
                category: category
            )
            isSaving = false
            dismiss()
        }
    }
}

// MARK: - Add Category

struct AddCategorySheet: View {
    @EnvironmentObject private var data: DataManager
    @Environment(\.dismiss) private var dismiss

    @State private var name = ""
    @State private var limitText = ""
    @State private var symbol = "tag"
    @State private var color: CategoryColor = .blue
    @State private var isProtected = false
    @State private var isSavingsGoal = false
    @State private var isSaving = false

    private let symbols = ["tag", "house", "cart", "car", "bolt", "heart", "gift", "book", "pawprint", "cross.case", "airplane", "gamecontroller"]

    private var canSave: Bool {
        !name.trimmingCharacters(in: .whitespaces).isEmpty && Money.cents(fromDollars: limitText) > 0
    }

    var body: some View {
        FormSheet(title: "Add category", saveTitle: "Add category", canSave: canSave, isSaving: isSaving, onSave: save) {
            field("Name") {
                TextField("", text: $name, prompt: Text("Groceries").foregroundStyle(Theme.darkTextSecondary))
                    .inputField()
            }

            field("Monthly limit") {
                MoneyField(text: $limitText, prompt: "400.00")
            }

            field("Color") {
                HStack(spacing: 12) {
                    ForEach(CategoryColor.allCases, id: \.self) { option in
                        Button {
                            color = option
                        } label: {
                            Circle()
                                .fill(option.tint)
                                .frame(width: 36, height: 36)
                                .overlay(
                                    Circle().stroke(Theme.white, lineWidth: color == option ? 3 : 0)
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            field("Icon") {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 6), spacing: 10) {
                    ForEach(symbols, id: \.self) { option in
                        Button {
                            symbol = option
                        } label: {
                            Image(systemName: option)
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundStyle(symbol == option ? Theme.white : Theme.mediumGray)
                                .frame(width: 44, height: 44)
                                .background(
                                    symbol == option ? color.tint : Theme.darkSurfaceElevated,
                                    in: RoundedRectangle(cornerRadius: 10)
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            VStack(spacing: 0) {
                Toggle("Protected essential", isOn: $isProtected)
                    .padding(.vertical, 12)
                Divider().overlay(Theme.darkBorder)
                Toggle("Savings goal", isOn: $isSavingsGoal)
                    .padding(.vertical, 12)
            }
            .font(.system(size: 16, weight: .semibold))
            .foregroundStyle(Theme.white)
            .tint(Theme.blue)
            .padding(.horizontal, 16)
            .darkCard()
        }
    }

    private func save() {
        guard canSave else { return }
        isSaving = true
        Task {
            await data.addCategory(
                name: name,
                limitDollars: dollars(from: limitText),
                symbol: symbol,
                color: color,
                isProtected: isProtected,
                isSavingsGoal: isSavingsGoal
            )
            isSaving = false
            dismiss()
        }
    }
}

// MARK: - Edit Income

struct EditIncomeSheet: View {
    @EnvironmentObject private var data: DataManager
    @Environment(\.userProfile) private var profile
    @Environment(\.dismiss) private var dismiss

    @State private var incomeText = ""
    @State private var isSaving = false

    private var incomeCents: Int { Money.cents(fromDollars: incomeText) }

    var body: some View {
        FormSheet(title: "Monthly income", canSave: incomeCents > 0, isSaving: isSaving, onSave: save) {
            Text("Enter your typical take-home pay for one month. This becomes your monthly budget.")
                .font(.system(size: 15))
                .foregroundStyle(Theme.darkTextSecondary)
                .fixedSize(horizontal: false, vertical: true)

            field("Monthly take-home income") {
                MoneyField(text: $incomeText, prompt: "5,200.00")
            }

            if incomeCents > 0 {
                HStack {
                    Text("Available to plan")
                        .font(.system(size: 15))
                        .foregroundStyle(Theme.darkTextSecondary)
                    Spacer()
                    Text(Money.format(incomeCents))
                        .font(.system(size: 17, weight: .bold))
                        .foregroundStyle(Theme.white)
                }
                .padding(16)
                .darkCard()
            }
        }
        .onAppear {
            let current = data.monthlyIncomeCents > 0 ? data.monthlyIncomeCents : profile.monthlyIncomeCents
            if current > 0 {
                incomeText = Money.formatWhileTyping(String(format: "%.2f", Double(current) / 100))
            }
        }
    }

    private func save() {
        guard incomeCents > 0 else { return }
        isSaving = true
        Task {
            await data.updateIncome(Double(incomeCents) / 100)
            profile.monthlyIncomeCents = incomeCents
            profile.save()
            isSaving = false
            dismiss()
        }
    }
}

// MARK: - Edit Home & Energy

/// ZIP code and electric details used by the Utilities forecast and electric budget calculator.
struct EditHomeSheet: View {
    @Environment(\.userProfile) private var profile
    @Environment(\.dismiss) private var dismiss

    @State private var zipText = ""
    @State private var budgetText = ""
    @State private var kilowattsText = ""
    @State private var priceText = ""
    @State private var isSaving = false

    private var zipError: String? {
        zipText.isEmpty || zipText.count == 5 ? nil : "Enter a 5-digit ZIP code."
    }

    /// The typed values as they would be saved.
    private var editedHome: HomeSettings {
        var home = HomeSettings()
        home.electricBudgetCents = Money.cents(fromDollars: budgetText)
        home.acKilowatts = number(kilowattsText) ?? 0
        home.pricePerKWh = number(priceText) ?? 0
        return home
    }

    private var hasChanges: Bool {
        zipText != profile.zipCode || editedHome != profile.home
    }

    var body: some View {
        FormSheet(title: "Home & energy", canSave: hasChanges && zipError == nil, isSaving: isSaving, onSave: save) {
            Text("Used for your local forecast and the electric budget calculator on the Utilities screen.")
                .font(.system(size: 15))
                .foregroundStyle(Theme.darkTextSecondary)
                .fixedSize(horizontal: false, vertical: true)

            VStack(alignment: .leading, spacing: 6) {
                LargeNumberField(
                    label: "ZIP code",
                    text: $zipText,
                    prompt: "33101",
                    allowsDecimal: false,
                    format: { String($0.filter { $0.isASCII && $0.isNumber }.prefix(5)) }
                )

                if let zipError {
                    ErrorText(zipError)
                }
            }

            LargeNumberField(label: "Monthly electric budget", text: $budgetText, prompt: "150.00", prefix: "$", format: { Money.formatWhileTyping($0) })
            LargeNumberField(label: "AC power", text: $kilowattsText, prompt: "3.5", suffix: "kW")
            LargeNumberField(label: "Price per kilowatt-hour", text: $priceText, prompt: "0.15", prefix: "$")
        }
        .onAppear {
            zipText = profile.zipCode
            let home = profile.home
            if home.electricBudgetCents > 0 {
                budgetText = Money.formatWhileTyping(String(format: "%.2f", Double(home.electricBudgetCents) / 100))
            }
            if home.acKilowatts > 0 { kilowattsText = plainDecimal(home.acKilowatts) }
            if home.pricePerKWh > 0 { priceText = plainDecimal(home.pricePerKWh) }
        }
    }

    private func save() {
        let zip = zipText
        let home = editedHome
        isSaving = true

        Task {
            if zip != profile.zipCode {
                // Look up the city first so the weather card's title updates along with the forecast.
                profile.locationName = zip.isEmpty ? nil : await placeName(forZip: zip)
                profile.zipCode = zip
            }
            profile.home = home
            profile.save()
            isSaving = false
            dismiss()
        }
    }

    /// "City, ST" for a US ZIP code, matching what onboarding stores. Nil if the lookup fails.
    private func placeName(forZip zip: String) async -> String? {
        guard let place = try? await CLGeocoder().geocodeAddressString("\(zip), USA").first,
              let city = place.locality ?? place.subAdministrativeArea else { return nil }
        return city + (place.administrativeArea.map { ", \($0)" } ?? "")
    }

    /// Reads a typed number, ignoring "$" and thousands separators.
    private func number(_ text: String) -> Double? {
        Double(text.filter { $0.isNumber || $0 == "." })
    }

    /// Formats a decimal for editing with a "." separator and no grouping, e.g. 0.145 or 3.5.
    private func plainDecimal(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(0...4)).grouping(.never).locale(Locale(identifier: "en_US_POSIX")))
    }
}

// MARK: - Log Spending

struct AddTransactionSheet: View {
    @EnvironmentObject private var data: DataManager
    @Environment(\.dismiss) private var dismiss

    var preselected: Category?

    @State private var amountText = ""
    @State private var merchant = ""
    @State private var date = Date()
    @State private var categoryIndex = 0
    @State private var isSaving = false

    private var canSave: Bool {
        Money.cents(fromDollars: amountText) > 0 && data.categories.indices.contains(categoryIndex)
    }

    var body: some View {
        FormSheet(title: "Log spending", saveTitle: "Log spending", canSave: canSave, isSaving: isSaving, onSave: save) {
            field("Amount") {
                MoneyField(text: $amountText, prompt: "21.67")
            }

            field("Category") {
                if data.categories.isEmpty {
                    Text("Add a budget category first.")
                        .font(.system(size: 14))
                        .foregroundStyle(Theme.orange)
                } else {
                    MenuField(options: Array(data.categories.indices), selection: $categoryIndex) { data.categories[$0].name }
                }
            }

            field("Where (optional)") {
                TextField("", text: $merchant, prompt: Text("Grocery store").foregroundStyle(Theme.darkTextSecondary))
                    .inputField()
            }

            field("Date") {
                DatePicker("", selection: $date, in: ...Date(), displayedComponents: .date)
                    .labelsHidden()
                    .datePickerStyle(.compact)
                    .tint(Theme.blue)
                    .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
                    .padding(.horizontal, 16)
                    .background(Theme.darkSurface, in: RoundedRectangle(cornerRadius: 10))
                    .overlay(RoundedRectangle(cornerRadius: 10).stroke(Theme.darkBorder, lineWidth: 1))
            }
        }
        .onAppear {
            if let preselected, let index = data.categories.firstIndex(where: { $0.id == preselected.id }) {
                categoryIndex = index
            }
        }
    }

    private func save() {
        guard canSave else { return }
        isSaving = true
        let category = data.categories[categoryIndex]
        Task {
            await data.addTransaction(amount: dollars(from: amountText), category: category, merchant: merchant, date: date)
            isSaving = false
            dismiss()
        }
    }
}

// MARK: - Edit Utility

struct EditUtilitySheet: View {
    @EnvironmentObject private var data: DataManager
    @Environment(\.dismiss) private var dismiss

    let utility: UtilityAccount

    @State private var provider = ""
    @State private var estimateText = ""
    @State private var lastBillText = ""
    @State private var projectedText = ""
    @State private var isSaving = false

    var body: some View {
        FormSheet(title: utility.type.displayName, canSave: true, isSaving: isSaving, onSave: save) {
            Text("Enter what you know from your latest statement. Estimates can be rough; you can update them any time.")
                .font(.system(size: 15))
                .foregroundStyle(Theme.darkTextSecondary)
                .fixedSize(horizontal: false, vertical: true)

            field("Provider (optional)") {
                TextField("", text: $provider, prompt: Text("Florida Power & Light").foregroundStyle(Theme.darkTextSecondary))
                    .inputField()
            }

            field("This month's estimate") {
                MoneyField(text: $estimateText, prompt: "74.00")
            }

            field("Last bill") {
                MoneyField(text: $lastBillText, prompt: "68.00")
            }

            field("Projected next bill") {
                MoneyField(text: $projectedText, prompt: "80.00")
            }
        }
        .onAppear {
            provider = utility.provider
            estimateText = prefill(utility.currentEstimateCents)
            lastBillText = prefill(utility.lastBillCents)
            projectedText = prefill(utility.projectedBillCents)
        }
    }

    private func prefill(_ cents: Int) -> String {
        cents > 0 ? Money.formatWhileTyping(String(format: "%.2f", Double(cents) / 100)) : ""
    }

    private func save() {
        isSaving = true
        var updated = utility
        updated.provider = provider.trimmingCharacters(in: .whitespaces)
        updated.currentEstimateCents = Money.cents(fromDollars: estimateText)
        updated.lastBillCents = Money.cents(fromDollars: lastBillText)
        updated.projectedBillCents = Money.cents(fromDollars: projectedText)
        Task {
            await data.save(updated)
            isSaving = false
            dismiss()
        }
    }
}

// MARK: - Helpers

/// Label above a form control.
@ViewBuilder
private func field<Control: View>(_ label: String, @ViewBuilder control: () -> Control) -> some View {
    VStack(alignment: .leading, spacing: 8) {
        FieldLabel(label)
        control()
    }
}
