import SwiftUI

/// Utilities / AC & Heating: live local weather, utility spending and estimates, usage, and tips.
struct UtilitiesView: View {
    @EnvironmentObject private var data: DataManager
    @Environment(\.userProfile) private var profile

    @State private var targetTemperature = 70
    @State private var weather: WeatherSnapshot?
    @State private var weatherError: String?
    @State private var isLoadingWeather = false
    @State private var editingUtility: UtilityAccount?
    @State private var isLoggingSpending = false

    // Electric budget calculator inputs, kept as typed text. Budget, AC power, and price come from Settings › Home & energy.
    @State private var billSoFarText = ""
    @State private var acHoursText = ""

    private var hasZip: Bool { profile.zipCode.count == 5 }

    private var electricEstimateCents: Int {
        data.utilities.first { $0.type == .electric }?.currentEstimateCents ?? 0
    }

    private var utilitiesCategory: Category? {
        data.categories.first { $0.name.localizedCaseInsensitiveContains("utilit") }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                header
                weatherCard
                fiveDayForecastCard
                spendingCard
                electricCalculatorCard

                if let weather, weather.isHeatAdvisory {
                    temperatureRiskCard(weather)
                }

                if let weather {
                    weeklyForecastCard(weather)
                }

                usageCard
                utilityRows

                PrimaryButton(title: "Log utility spending", style: .blue) {
                    isLoggingSpending = true
                }
                .padding(.top, 4)

                assistantSection
                recommendationSection
            }
            .padding(.horizontal, 20)
            .padding(.top, 16)
            .padding(.bottom, 24)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(Theme.darkBackground.ignoresSafeArea())
        .task(id: profile.zipCode) {
            await loadWeather()
        }
        .onAppear {
            targetTemperature = profile.thermostat.targetTemperatureF
        }
        .refreshable {
            if let userId = data.userId {
                await data.refreshAll(userId: userId)
            }
            await loadWeather()
        }
        .sheet(item: $editingUtility) { utility in
            EditUtilitySheet(utility: utility)
        }
        .sheet(isPresented: $isLoggingSpending) {
            AddTransactionSheet(preselected: utilitiesCategory)
        }
    }

    // MARK: - Header

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Utilities")
                .font(.system(size: 28, weight: .bold))
                .foregroundStyle(Theme.white)

            Text("Home climate overview")
                .font(.system(size: 16))
                .foregroundStyle(Theme.darkTextSecondary)
        }
        .padding(.bottom, 4)
    }

    // MARK: - Weather & Thermostat

    private var weatherCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionLabel(hasZip && !profile.city.isEmpty ? "\(profile.city) Weather" : "Local Weather")

            if let weather {
                HStack(alignment: .center) {
                    Text("\(weather.currentF)°")
                        .font(.system(size: 36, weight: .bold))
                        .foregroundStyle(Theme.white)

                    Spacer()

                    if weather.isHeatAdvisory {
                        OutlinePill(text: "Heat advisory", tint: Theme.orange)
                    }
                }

                Text("Feels like \(weather.feelsLikeF)°")
                    .font(.system(size: 14))
                    .foregroundStyle(Theme.darkTextSecondary)
            } else if isLoadingWeather {
                HStack(spacing: 10) {
                    ProgressView()
                        .tint(Theme.white)
                    Text("Checking the forecast…")
                        .font(.system(size: 14))
                        .foregroundStyle(Theme.darkTextSecondary)
                }
                .frame(minHeight: 60)
            } else if !hasZip {
                Text("Add your home ZIP code to see local weather and heat alerts.")
                    .font(.system(size: 14))
                    .foregroundStyle(Theme.darkTextSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(minHeight: 60)
            } else {
                Text(weatherError ?? "Weather isn't available right now. Pull down to try again.")
                    .font(.system(size: 14))
                    .foregroundStyle(Theme.orange)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(minHeight: 60)
            }

            HStack(spacing: 10) {
                ThermostatButton(label: "−") {
                    targetTemperature -= 1
                }

                ThermostatButton(label: "Set \(targetTemperature)°", isEmphasized: true) {
                    // Remember the preferred temperature on the user's profile.
                    profile.thermostat.targetTemperatureF = targetTemperature
                    profile.save()
                }

                ThermostatButton(label: "+") {
                    targetTemperature += 1
                }
            }
            .padding(.top, 8)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .darkCard()
    }

    // MARK: - 5-Day Forecast

    private var fiveDayForecastCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionLabel("5-Day Forecast")

            if let weather {
                HStack(spacing: 8) {
                    ForEach(weather.days.prefix(5)) { day in
                        ForecastDayColumn(day: day)
                    }
                }
            } else if isLoadingWeather {
                HStack(spacing: 10) {
                    ProgressView()
                        .tint(Theme.white)
                    Text("Loading the forecast…")
                        .font(.system(size: 16))
                        .foregroundStyle(Theme.darkTextSecondary)
                }
                .frame(maxWidth: .infinity, minHeight: 80, alignment: .leading)
            } else if !hasZip {
                Text("Add your home ZIP code to see your 5-day forecast.")
                    .font(.system(size: 16))
                    .foregroundStyle(Theme.darkTextSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(minHeight: 80)
            } else {
                Text("We couldn't load the forecast right now. Check your connection, then pull down to try again.")
                    .font(.system(size: 16))
                    .foregroundStyle(Theme.orange)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(minHeight: 80)
            }

            Text("Weather data by Open-Meteo.com")
                .font(.system(size: 13))
                .foregroundStyle(Theme.darkTextSecondary)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .darkCard()
    }

    // MARK: - Utility Spending

    private var spendingCard: some View {
        let spentCents = data.currentSummary?.utilitySpentCents ?? 0
        let projectedCents = data.utilities.reduce(0) { $0 + $1.projectedBillCents }

        return VStack(alignment: .leading, spacing: 10) {
            SectionLabel("Utility Spending")

            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(Money.format(spentCents)) spent")
                        .font(.system(size: 26, weight: .bold))
                        .foregroundStyle(Theme.white)

                    Text("this month")
                        .font(.system(size: 14))
                        .foregroundStyle(Theme.darkTextSecondary)
                }

                Spacer()

                VStack(alignment: .trailing, spacing: 2) {
                    Text("Projected bills")
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.darkTextSecondary)

                    Text(projectedCents > 0 ? Money.format(projectedCents) : "—")
                        .font(.system(size: 24, weight: .bold))
                        .foregroundStyle(Theme.white)
                }
            }

            if let change = data.utilityChangeCents, change != 0 {
                let tint = change > 0 ? Theme.orange : Theme.green
                Text("\(Money.format(abs(change))) \(change > 0 ? "higher" : "lower") than last month")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(tint)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(tint.opacity(0.18), in: RoundedRectangle(cornerRadius: 8))
                    .overlay(
                        RoundedRectangle(cornerRadius: 8)
                            .stroke(tint, lineWidth: 1)
                    )
            }

            if let weather, let today = weather.days.first, let cost = coolingCostCents(for: today, in: weather) {
                Text("Daily cooling estimate: ~\(Money.format(cost)) based on the \(today.highF)°F forecast.")
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.darkTextSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            } else if electricEstimateCents == 0 {
                Text("Tap a utility below to enter your current estimates.")
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.darkTextSecondary)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .darkCard()
    }

    /// Spreads the monthly electric estimate across the forecast week in proportion to each day's heat
    /// above 65°F, so hotter days carry more of the cost. Nil until an electric estimate is entered.
    private func coolingCostCents(for day: WeatherSnapshot.Day, in weather: WeatherSnapshot) -> Int? {
        guard electricEstimateCents > 0 else { return nil }
        let dailyBase = Double(electricEstimateCents) / 30
        let degreeDays = weather.days.map { Double(max($0.highF - 65, 0)) }
        let total = degreeDays.reduce(0, +)
        guard total > 0 else { return Int(dailyBase) }
        let share = Double(max(day.highF - 65, 0)) * Double(weather.days.count) / total
        return Int(dailyBase * share)
    }

    // MARK: - Electric Budget Calculator

    /// Calculator results. Each value stays nil until the inputs it depends on are filled in and valid.
    private struct ElectricEstimate {
        var dailyAverage: Double?
        var projectedTotal: Double?
        /// Positive when the projection is over budget, negative when under.
        var overBudget: Double?
        var dailyAllowance: Double?
        var acCostToday: Double?
        /// AC cost today as a fraction of the daily allowance (0.25 = 25%).
        var acShareOfAllowance: Double?
    }

    /// Today's day of the month, counted as elapsed (the 12th means 12 days elapsed).
    private var daysElapsed: Int {
        Calendar.current.component(.day, from: Date())
    }

    private var daysInMonth: Int {
        Calendar.current.range(of: .day, in: .month, for: Date())?.count ?? 30
    }

    // Saved values from Settings › Home & energy; nil until the user sets them.
    private var savedBudget: Double? {
        profile.home.electricBudgetCents > 0 ? Double(profile.home.electricBudgetCents) / 100 : nil
    }

    private var savedKilowatts: Double? {
        profile.home.acKilowatts > 0 ? profile.home.acKilowatts : nil
    }

    private var savedPricePerKWh: Double? {
        profile.home.pricePerKWh > 0 ? profile.home.pricePerKWh : nil
    }

    /// Names of the Home & energy values the calculator still needs.
    private var missingHomeValues: [String] {
        var missing: [String] = []
        if savedBudget == nil { missing.append("electric budget") }
        if savedKilowatts == nil { missing.append("AC power") }
        if savedPricePerKWh == nil { missing.append("price per kilowatt-hour") }
        return missing
    }

    private var hoursError: String? {
        guard let hours = number(acHoursText), hours > 24 else { return nil }
        return "There are only 24 hours in a day."
    }

    private var electricEstimate: ElectricEstimate {
        var result = ElectricEstimate()
        let budget = savedBudget

        if let bill = number(billSoFarText) {
            let average = bill / Double(daysElapsed)
            let projected = average * Double(daysInMonth)
            result.dailyAverage = average
            result.projectedTotal = projected
            if let budget {
                result.overBudget = projected - budget
            }

            // What's left of the budget, spread evenly over the days still to come.
            let remainingDays = daysInMonth - daysElapsed
            if let budget, remainingDays > 0 {
                result.dailyAllowance = (budget - bill) / Double(remainingDays)
            }
        }

        if hoursError == nil,
           let kilowatts = savedKilowatts,
           let price = savedPricePerKWh,
           let hours = number(acHoursText) {
            result.acCostToday = kilowatts * price * hours
        }

        if let cost = result.acCostToday, let allowance = result.dailyAllowance, allowance > 0 {
            result.acShareOfAllowance = cost / allowance
        }

        return result
    }

    private var electricCalculatorCard: some View {
        let estimate = electricEstimate

        return VStack(alignment: .leading, spacing: 16) {
            SectionLabel("Electric Budget Calculator")

            savedHomeSummary

            LargeNumberField(label: "Bill so far this month", text: $billSoFarText, prompt: "62.00", prefix: "$", format: { Money.formatWhileTyping($0) })

            VStack(alignment: .leading, spacing: 6) {
                LargeNumberField(label: "Hours of AC today", text: $acHoursText, prompt: "8", suffix: "hours")

                if let hoursError {
                    ErrorText(hoursError)
                }
            }

            Divider()
                .overlay(Theme.darkBorder)

            VStack(spacing: 0) {
                CalculatorResultRow(title: "Daily average so far", value: dollars(estimate.dailyAverage))
                CalculatorResultRow(title: "Projected month total", value: dollars(estimate.projectedTotal))
                overUnderRow(estimate.overBudget)
                allowanceRow(estimate.dailyAllowance)
                CalculatorResultRow(title: "AC cost today", value: dollars(estimate.acCostToday))
                CalculatorResultRow(
                    title: "AC share of daily allowance",
                    value: estimate.acShareOfAllowance.map { $0.formatted(.percent.precision(.fractionLength(0))) } ?? "—",
                    tint: (estimate.acShareOfAllowance ?? 0) > 1 ? Theme.red : Theme.white,
                    showsDivider: false
                )
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .darkCard()
    }

    /// The saved Home & energy values and today's place in the month, so the user can see what the math uses.
    private var savedHomeSummary: some View {
        VStack(alignment: .leading, spacing: 0) {
            CalculatorResultRow(title: "Monthly budget", value: dollars(savedBudget))
            CalculatorResultRow(title: "AC power", value: savedKilowatts.map { "\($0.formatted()) kW" } ?? "—")
            CalculatorResultRow(
                title: "Price per kWh",
                value: savedPricePerKWh.map { $0.formatted(.currency(code: "USD").precision(.fractionLength(2...4))) } ?? "—"
            )
            CalculatorResultRow(title: "Today", value: "Day \(daysElapsed) of \(daysInMonth)", showsDivider: false)

            Text(missingHomeValues.isEmpty
                 ? "Change these in Settings › Home & energy."
                 : "Add your \(missingHomeValues.formatted(.list(type: .and))) in Settings › Home & energy to see every result.")
                .font(.system(size: 14))
                .foregroundStyle(missingHomeValues.isEmpty ? Theme.darkTextSecondary : Theme.orange)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 4)
        }
    }

    private func overUnderRow(_ overBudget: Double?) -> some View {
        guard let overBudget else {
            return CalculatorResultRow(title: "Over / under budget", value: "—")
        }
        let cents = Int((overBudget * 100).rounded())
        if cents > 0 {
            return CalculatorResultRow(title: "Over budget by", value: Money.format(cents, alwaysShowCents: true), tint: Theme.red)
        } else if cents < 0 {
            return CalculatorResultRow(title: "Under budget by", value: Money.format(-cents, alwaysShowCents: true), tint: Theme.green)
        }
        return CalculatorResultRow(title: "Over / under budget", value: "On budget", tint: Theme.green)
    }

    private func allowanceRow(_ allowance: Double?) -> some View {
        // A negative allowance means the bill has already passed the budget.
        if let allowance, allowance <= 0 {
            return CalculatorResultRow(
                title: "Daily allowance left",
                value: "$0",
                tint: Theme.red,
                note: "You've already reached this month's budget."
            )
        }
        return CalculatorResultRow(title: "Daily allowance left", value: dollars(allowance))
    }

    /// Formats a dollar value with cents, or "—" when it can't be calculated yet.
    private func dollars(_ value: Double?) -> String {
        guard let value else { return "—" }
        return Money.format(Int((value * 100).rounded()), alwaysShowCents: true)
    }

    /// Reads a typed number, ignoring "$" and thousands separators.
    private func number(_ text: String) -> Double? {
        Double(text.filter { $0.isNumber || $0 == "." })
    }

    // MARK: - Temperature Risk

    private func temperatureRiskCard(_ weather: WeatherSnapshot) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionLabel("Temperature Risk")

            HStack(alignment: .center, spacing: 10) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Theme.white)

                Text("Heat advisory today — stay hydrated and limit outdoor activity")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Theme.white)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.vertical, 12)
            .padding(.horizontal, 14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.orange.opacity(0.22), in: RoundedRectangle(cornerRadius: 10))
            .overlay(alignment: .leading) {
                Rectangle()
                    .fill(Theme.orange)
                    .frame(width: 4)
            }
            .clipShape(RoundedRectangle(cornerRadius: 10))

            Text("Forecast high: \(weather.todayHighF)°F · AC recommended")
                .font(.system(size: 13))
                .foregroundStyle(Theme.darkTextSecondary)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .darkCard()
    }

    // MARK: - Weekly Forecast

    private func weeklyForecastCard(_ weather: WeatherSnapshot) -> some View {
        let costs = weather.days.map { coolingCostCents(for: $0, in: weather) }
        let weeklyTotal = costs.compactMap { $0 }.reduce(0, +)
        let hasCosts = costs.contains { $0 != nil }

        return VStack(alignment: .leading, spacing: 0) {
            SectionLabel(hasCosts ? "Weekly Forecast Budget" : "Weekly Forecast")
                .padding(.bottom, 6)

            ForEach(Array(weather.days.enumerated()), id: \.element.id) { index, day in
                HStack {
                    Text(day.weekday)
                        .font(.system(size: 15))
                        .foregroundStyle(Theme.mediumGray)

                    Spacer()

                    Text(costs[index].map { "\(day.highF)°F ~\(Money.format($0))" } ?? "\(day.highF)°F")
                        .font(.system(size: 15))
                        .foregroundStyle(Theme.mediumGray)
                }
                .frame(minHeight: 44)

                if index < weather.days.count - 1 {
                    Divider()
                        .overlay(Theme.darkBorder)
                }
            }

            if hasCosts {
                Text("Est. weekly cooling cost: ~\(Money.format(weeklyTotal))")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(Theme.white)
                    .padding(.top, 8)

                Text("Spreads your electric estimate across the week by each day's heat.")
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.darkTextSecondary)
                    .padding(.top, 4)
            } else {
                Text("Enter your electric estimate below to see daily cooling costs.")
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.darkTextSecondary)
                    .padding(.top, 8)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .darkCard()
    }

    // MARK: - 7-Day Usage

    private var usageCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionLabel("7-Day Usage")

            if data.usage.isEmpty {
                Text("No daily usage recorded yet. Once your utility provider or smart meter is connected, your last seven days appear here.")
                    .font(.system(size: 14))
                    .foregroundStyle(Theme.darkTextSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                let peak = data.usage.map(\.estimatedCostCents).max() ?? 0

                HStack(alignment: .bottom, spacing: 10) {
                    ForEach(data.usage) { day in
                        let isLatest = day.id == data.usage.last?.id
                        let fraction = peak > 0 ? Double(day.estimatedCostCents) / Double(peak) : 0

                        VStack(spacing: 8) {
                            RoundedRectangle(cornerRadius: 8)
                                .fill(isLatest ? Theme.orange : Theme.darkSurfaceElevated)
                                .frame(height: max(110 * fraction, 6))

                            Text(day.date.formatted(.dateTime.weekday(.abbreviated)))
                                .font(.system(size: 12))
                                .foregroundStyle(Theme.darkTextSecondary)
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
                .frame(height: 140, alignment: .bottom)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .darkCard()
    }

    // MARK: - Utility Rows

    private var utilityRows: some View {
        VStack(spacing: 0) {
            ForEach(data.utilities) { utility in
                Button {
                    editingUtility = utility
                } label: {
                    UtilityRow(
                        symbol: utility.type.symbol,
                        title: utility.type.displayName,
                        subtitle: subtitle(for: utility),
                        amount: utility.currentEstimateCents > 0 ? "\(Money.format(utility.currentEstimateCents)) est." : "—"
                    )
                }
                .buttonStyle(.plain)

                if utility.id != data.utilities.last?.id {
                    Divider()
                        .overlay(Theme.darkBorder)
                }
            }
        }
        .padding(.top, 4)
    }

    private func subtitle(for utility: UtilityAccount) -> String {
        if !utility.provider.isEmpty { return utility.provider }
        return utility.currentEstimateCents > 0 ? "Estimate entered" : "Tap to enter your estimate"
    }

    // MARK: - AI Utility Assistant

    private var assistantSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("AI Utility Assistant")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Theme.white)

                Spacer()

                Text("Utilities")
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.darkTextSecondary)
            }
            .padding(.top, 8)

            HStack(alignment: .top, spacing: 10) {
                Circle()
                    .fill(Theme.blue)
                    .frame(width: 8, height: 8)
                    .padding(.top, 6)

                Text("Ask about cooling costs, efficiency tips, or ways to lower your next bill.")
                    .font(.system(size: 15))
                    .foregroundStyle(Theme.mediumGray)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .darkCard()

            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    SuggestionChip(text: "Why is cooling so high?")
                    SuggestionChip(text: "Heating vs cooling cost")
                }

                HStack(spacing: 8) {
                    SuggestionChip(text: "Save on AC this month")
                    SuggestionChip(text: "Efficiency tips")
                }
            }

            HStack(spacing: 10) {
                QuickActionTile(title: "Cost check", subtitle: "Compare AC and heating")
                QuickActionTile(title: "Bill forecast", subtitle: "See next bill estimate")
            }
        }
    }

    // MARK: - Recommendation

    private var recommendation: (title: String, message: String) {
        if let weather, weather.isHeatAdvisory {
            return (
                "Safe cooling tip for today",
                "Keep necessary cooling on. If comfortable, try adjusting the thermostat only 1–2°F. Close blinds during peak sun and use a fan for comfort. Never sacrifice health, prescribed cooling, or heat-safety needs."
            )
        }
        return (
            "Steady settings save more",
            "Holding your thermostat near \(targetTemperature)° costs less than big swings. Adjust by a degree or two at a time and let the system catch up."
        )
    }

    private var recommendationSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionLabel("Recommendation")
                .padding(.top, 8)

            HStack(alignment: .center, spacing: 12) {
                Image(systemName: "sparkles")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(Theme.white)
                    .frame(width: 40, height: 40)
                    .background(Theme.green, in: Circle())

                VStack(alignment: .leading, spacing: 6) {
                    Text(recommendation.title)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(Theme.white)

                    Text(recommendation.message)
                        .font(.system(size: 14))
                        .foregroundStyle(Theme.mediumGray)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.green.opacity(0.22), in: RoundedRectangle(cornerRadius: 12))
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(Theme.green, lineWidth: 1)
            )
        }
    }

    // MARK: - Weather Loading

    private func loadWeather() async {
        guard hasZip else {
            weather = nil
            return
        }

        isLoadingWeather = true
        weatherError = nil
        do {
            weather = try await WeatherService.fetch(zipCode: profile.zipCode)
        } catch {
            weatherError = error.localizedDescription
        }
        isLoadingWeather = false
    }
}

// MARK: - Components

/// Outlined capsule tag, e.g. "Heat advisory".
private struct OutlinePill: View {
    let text: String
    let tint: Color

    var body: some View {
        Text(text)
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(tint)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(tint.opacity(0.15), in: Capsule())
            .overlay(
                Capsule()
                    .stroke(tint, lineWidth: 1)
            )
    }
}

/// One day in the 5-day forecast row: day name above the high temperature.
private struct ForecastDayColumn: View {
    let day: WeatherSnapshot.Day

    var body: some View {
        VStack(spacing: 6) {
            Text(day.weekday)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(Theme.mediumGray)

            Text("\(day.highF)°")
                .font(.system(size: 22, weight: .bold))
                .foregroundStyle(day.highF >= 95 ? Theme.orange : Theme.white)
        }
        .frame(maxWidth: .infinity, minHeight: 72)
        .background(Theme.darkSurfaceElevated, in: RoundedRectangle(cornerRadius: 10))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(day.date.formatted(.dateTime.weekday(.wide))), high of \(day.highF) degrees")
    }
}

/// One calculated value in the electric budget calculator.
private struct CalculatorResultRow: View {
    let title: String
    let value: String
    var tint: Color = Theme.white
    var note: String?
    var showsDivider = true

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Text(title)
                    .font(.system(size: 16))
                    .foregroundStyle(Theme.mediumGray)
                    .fixedSize(horizontal: false, vertical: true)

                Spacer(minLength: 8)

                Text(value)
                    .font(.system(size: 22, weight: .bold))
                    .foregroundStyle(tint)
            }
            .frame(minHeight: 52)

            if let note {
                Text(note)
                    .font(.system(size: 14))
                    .foregroundStyle(tint)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.bottom, 10)
            }

            if showsDivider {
                Divider()
                    .overlay(Theme.darkBorder)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// Thermostat control button used in the −  /  Set  /  + row.
private struct ThermostatButton: View {
    let label: String
    var isEmphasized = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(label)
                .font(.system(size: 16, weight: isEmphasized ? .bold : .semibold))
                .foregroundStyle(Theme.white)
                .frame(maxWidth: .infinity, minHeight: 48)
                .background(Theme.darkSurfaceElevated, in: RoundedRectangle(cornerRadius: 10))
        }
        .buttonStyle(.plain)
    }
}

/// Utility line item with icon well, estimate, and chevron.
private struct UtilityRow: View {
    let symbol: String
    let title: String
    let subtitle: String
    let amount: String

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: symbol)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(Theme.mediumGray)
                .frame(width: 36, height: 36)
                .background(Theme.darkSurfaceElevated, in: RoundedRectangle(cornerRadius: 8))

            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Theme.white)

                Text(subtitle)
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.darkTextSecondary)
            }

            Spacer(minLength: 8)

            Text(amount)
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(Theme.white)

            Image(systemName: "chevron.right")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Theme.darkTextSecondary)
        }
        .frame(minHeight: 52)
        .padding(.vertical, 6)
        .contentShape(Rectangle())
    }
}

/// Small suggested-prompt chip for the AI assistant.
private struct SuggestionChip: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.system(size: 13, weight: .medium))
            .foregroundStyle(Theme.mediumGray)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(Theme.darkSurfaceElevated, in: Capsule())
    }
}

/// Two-line quick action tile shown under the assistant chips.
private struct QuickActionTile: View {
    let title: String
    let subtitle: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Theme.white)

            Text(subtitle)
                .font(.system(size: 12))
                .foregroundStyle(Theme.darkTextSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(12)
        .frame(maxWidth: .infinity, minHeight: 60, alignment: .topLeading)
        .darkCard()
    }
}

#Preview {
    UtilitiesView()
        .environmentObject(DataManager())
        .preferredColorScheme(.dark)
}
