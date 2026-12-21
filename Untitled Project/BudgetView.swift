import SwiftUI

/// Budget / Categories: this month's summary, each category's progress, and the spending trend, all from the user's data.
struct BudgetView: View {
    @EnvironmentObject private var data: DataManager

    @State private var isAddingCategory = false
    @State private var isEditingIncome = false
    @State private var isLoggingSpending = false
    @State private var spendingCategory: Category? // delete

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                header
                summaryCard

                if data.categories.isEmpty {
                    emptyCategoriesCard
                } else {
                    ForEach(data.categories) { category in
                        Button {
                            spendingCategory = category
                            isLoggingSpending = true
                        } label: {
                            BudgetCategoryCard(
                                category: category,
                                spentCents: data.spentCents(for: category),
                                usageFraction: data.usageFraction(for: category),
                                statusText: data.statusText(for: category),
                                statusColor: data.statusColor(for: category)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }

                PrimaryButton(title: "+ Add category") {
                    isAddingCategory = true
                }
                .padding(.top, 4)

                OutlineButton(title: "Log spending") {
                    spendingCategory = nil
                    isLoggingSpending = true
                }

                SectionLabel("Budget History")
                    .padding(.top, 10)

                historyCard
            }
            .padding(.horizontal, 20)
            .padding(.top, 16)
            .padding(.bottom, 24)
        }
        .background(Theme.darkBackground.ignoresSafeArea())
        .refreshable {
            if let userId = data.userId {
                await data.refreshAll(userId: userId)
            }
        }
        .sheet(isPresented: $isAddingCategory) {
            AddCategorySheet()
        }
        .sheet(isPresented: $isLoggingSpending) {
            AddTransactionSheet(preselected: spendingCategory)
        }
        .sheet(isPresented: $isEditingIncome) {
            EditIncomeSheet()
        }
    }

    // MARK: - Header

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Budget")
                .font(.system(size: 28, weight: .bold))
                .foregroundStyle(Theme.white)

            Text(Date().formatted(.dateTime.month(.wide).year()))
                .font(.system(size: 16))
                .foregroundStyle(Theme.darkTextSecondary)
        }
        .padding(.bottom, 4)
    }

    // MARK: - Summary

    private var summaryCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            if data.budgetTotalCents == 0 {
                Text("Set your monthly income")
                    .font(.system(size: 22, weight: .bold))
                    .foregroundStyle(Theme.white)

                Text("Your income becomes the monthly budget these categories draw from.")
                    .font(.system(size: 14))
                    .foregroundStyle(Theme.darkTextSecondary)
                    .fixedSize(horizontal: false, vertical: true)

                Button {
                    isEditingIncome = true
                } label: {
                    Text("Set income")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Theme.blue)
                        .frame(minHeight: 44)
                }
                .buttonStyle(.plain)
            } else {
                HStack(alignment: .firstTextBaseline) {
                    Text("\(Money.format(data.remainingCents)) remaining")
                        .font(.system(size: 30, weight: .bold))
                        .foregroundStyle(Theme.white)

                    Spacer()

                    Button("Edit") {
                        isEditingIncome = true
                    }
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Theme.blue)
                    .buttonStyle(.plain)
                }

                Text("of \(Money.format(data.budgetTotalCents)) monthly budget")
                    .font(.system(size: 14))
                    .foregroundStyle(Theme.darkTextSecondary)

                ProgressBar(fraction: data.spentFraction, tint: data.budgetStatusColor)
                    .padding(.top, 8)

                Text("\(Int((data.spentFraction * 100).rounded()))% spent · \(UserProfile.daysLeftInMonth) days left")
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.darkTextSecondary)
                    .padding(.top, 2)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .darkCard()
    }

    // MARK: - Empty State

    private var emptyCategoriesCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("No categories yet")
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(Theme.white)

            Text("Categories like Housing, Food, and Utilities give each dollar a job. Add your first one below.")
                .font(.system(size: 14))
                .foregroundStyle(Theme.darkTextSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .darkCard()
    }

    // MARK: - History

    private var trendPoints: [TrendPoint] {
        let recent = Array(data.summaries.suffix(6))
        let peak = recent.map(\.totalSpentCents).max() ?? 0

        return recent.compactMap { summary in
            guard let id = summary.id, let month = DateFormatters.month.date(from: id) else { return nil }
            return TrendPoint(
                label: month.formatted(.dateTime.month(.abbreviated)),
                value: peak > 0 ? Double(summary.totalSpentCents) / Double(peak) : 0
            )
        }
    }

    private var historyCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            let points = trendPoints

            if points.count >= 2 {
                HStack {
                    Text("Spending trend")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(Theme.white)

                    Spacer()

                    if let percent = data.spendingTrendPercent {
                        Text("\(abs(percent))% \(percent <= 0 ? "better" : "higher")")
                            .font(.system(size: 13))
                            .foregroundStyle(percent <= 0 ? Theme.green : Theme.orange)
                    }
                }

                SpendingTrendChart(points: points)

                if let percent = data.spendingTrendPercent {
                    Text("Spending \(percent <= 0 ? "improved" : "increased") \(abs(percent))% since last month.")
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.darkTextSecondary)
                }
            } else {
                Text("Spending trend")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Theme.white)

                Text("Your month-to-month trend appears here once you have two months of spending.")
                    .font(.system(size: 14))
                    .foregroundStyle(Theme.darkTextSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .darkCard()
    }
}

// MARK: - Category Card

private struct BudgetCategoryCard: View {
    let category: Category
    let spentCents: Int
    let usageFraction: Double
    let statusText: String
    let statusColor: Color

    private var usageText: String {
        "\(Int((usageFraction * 100).rounded()))% \(category.isSavingsGoal ? "funded" : "used")"
    }

    private var usageHighlighted: Bool { usageFraction >= 0.75 }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: category.symbol)
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(category.color.tint)
                    .frame(width: 44, height: 44)
                    .background(category.color.iconBackground, in: Circle())

                VStack(alignment: .leading, spacing: 2) {
                    Text(category.name)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(Theme.white)

                    Text(usageText)
                        .font(.system(size: 14, weight: usageHighlighted ? .semibold : .regular))
                        .foregroundStyle(usageHighlighted ? category.color.tint : Theme.darkTextSecondary)
                }

                Spacer(minLength: 8)

                // Protected categories show the badge up top and the limit next to the amount.
                if category.isProtected {
                    ProtectedBadge()
                } else {
                    limitText
                }
            }

            HStack(alignment: .firstTextBaseline) {
                Text(Money.format(spentCents))
                    .font(.system(size: 26, weight: .bold))
                    .foregroundStyle(Theme.white)

                Spacer()

                if category.isProtected {
                    limitText
                }
            }

            ProgressBar(fraction: usageFraction, tint: category.color.tint)

            Text(statusText)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(statusColor)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .darkCard()
        .contentShape(Rectangle())
    }

    private var limitText: some View {
        Text("of \(Money.format(category.monthlyLimitCents))")
            .font(.system(size: 14))
            .foregroundStyle(Theme.darkTextSecondary)
    }
}

// MARK: - Protected Badge

private struct ProtectedBadge: View {
    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: "lock.fill")
                .font(.system(size: 10, weight: .semibold))

            Text("Protected")
                .font(.system(size: 12, weight: .semibold))
        }
        .foregroundStyle(Theme.red)
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(Theme.red.opacity(0.15), in: Capsule())
        .overlay(
            Capsule()
                .stroke(Theme.red, lineWidth: 1)
        )
    }
}

// MARK: - Spending Trend Chart

struct TrendPoint: Identifiable {
    let label: String
    /// Normalized 0...1 height within the chart.
    let value: Double

    var id: String { label }
}

/// Simple line chart with faint gridlines and month labels.
struct SpendingTrendChart: View {
    let points: [TrendPoint]

    var body: some View {
        VStack(spacing: 8) {
            GeometryReader { proxy in
                let width = proxy.size.width
                let height = proxy.size.height
                let coordinates = points.enumerated().map { index, point in
                    CGPoint(
                        x: width * CGFloat(index) / CGFloat(max(points.count - 1, 1)),
                        y: height * (1 - point.value)
                    )
                }

                ZStack {
                    // Horizontal gridlines at top, middle, and bottom.
                    ForEach(0..<3, id: \.self) { row in
                        Rectangle()
                            .fill(Theme.darkBorder)
                            .frame(height: 1)
                            .position(x: width / 2, y: height * CGFloat(row) / 2)
                    }

                    // Smoothed line through the points.
                    Path { path in
                        guard let first = coordinates.first else { return }
                        path.move(to: first)
                        for (previous, current) in zip(coordinates, coordinates.dropFirst()) {
                            let midX = (previous.x + current.x) / 2
                            path.addCurve(
                                to: current,
                                control1: CGPoint(x: midX, y: previous.y),
                                control2: CGPoint(x: midX, y: current.y)
                            )
                        }
                    }
                    .stroke(
                        Theme.white,
                        style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round)
                    )

                    // Data point markers; the latest month is emphasized.
                    ForEach(Array(coordinates.enumerated()), id: \.offset) { index, coordinate in
                        let isLatest = index == coordinates.count - 1
                        Circle()
                            .fill(Theme.white)
                            .frame(width: isLatest ? 12 : 8, height: isLatest ? 12 : 8)
                            .overlay(
                                Circle()
                                    .stroke(Theme.blue, lineWidth: isLatest ? 2 : 0)
                            )
                            .position(coordinate)
                    }
                }
            }
            .frame(height: 90)
            .padding(.vertical, 6)

            HStack {
                ForEach(points) { point in
                    Text(point.label)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Theme.mediumGray)

                    if point.id != points.last?.id {
                        Spacer()
                    }
                }
            }
        }
    }
}

#Preview {
    BudgetView()
        .environmentObject(DataManager())
        .preferredColorScheme(.dark)
}
