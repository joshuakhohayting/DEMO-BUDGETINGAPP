import SwiftUI

/// Home / Dashboard: alerts, this month's budget, upcoming bills, and a utility insight, all from the user's data.
struct HomeView: View {
    @EnvironmentObject private var data: DataManager
    @Environment(\.userProfile) private var profile

    @State private var isAddingBill = false
    @State private var isEditingIncome = false
    @State private var selectedBill: Bill?

    private var firstName: String {
        let name = data.displayName.isEmpty ? profile.fullName : data.displayName
        return name.split(separator: " ").first.map(String.init) ?? ""
    }

    private var greeting: String {
        let hour = Calendar.current.component(.hour, from: Date())
        let base = hour < 12 ? "Good morning" : hour < 17 ? "Good afternoon" : "Good evening"
        return firstName.isEmpty ? base : "\(base), \(firstName)"
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                header
                alertsSection
                budgetCard
                upcomingCard

                if let insight = utilityInsight {
                    insightCard(insight)
                }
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
        .sheet(isPresented: $isAddingBill) {
            AddBillSheet()
        }
        .sheet(isPresented: $isEditingIncome) {
            EditIncomeSheet()
        }
        .confirmationDialog(
            selectedBill?.name ?? "",
            isPresented: Binding(
                get: { selectedBill != nil },
                set: { if !$0 { selectedBill = nil } }
            ),
            titleVisibility: .visible,
            presenting: selectedBill
        ) { bill in
            Button("Mark as paid") {
                Task { await data.markPaid(bill) }
            }
            Button("Delete bill", role: .destructive) {
                Task { await data.deleteBill(bill) }
            }
            Button("Cancel", role: .cancel) {}
        } message: { bill in
            Text("\(Money.format(bill.amountCents)) due \(bill.dueDate.formatted(.dateTime.month(.abbreviated).day()))")
        }
    }

    // MARK: - Header

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(greeting)
                .font(.system(size: 28, weight: .bold))
                .foregroundStyle(Theme.white)

            Text("\(Date().formatted(.dateTime.month(.wide))) overview")
                .font(.system(size: 16))
                .foregroundStyle(Theme.darkTextSecondary)
        }
    }

    // MARK: - Alerts

    /// A card on the alerts list, built from a stored alert or an upcoming bill.
    private struct HomeAlert: Identifiable {
        let id: String
        let symbol: String
        let tint: Color
        let title: String
        let subtitle: String
        var bill: Bill?
        var stored: UserAlert?
    }

    private var alertItems: [HomeAlert] {
        var items = data.alerts.map { alert in
            HomeAlert(
                id: alert.id ?? alert.title,
                symbol: alert.symbol ?? "bell.fill",
                tint: alert.severity.tint,
                title: alert.title,
                subtitle: alert.actionLabel ?? alert.message,
                stored: alert
            )
        }

        // Bills that are overdue or due within five days surface as alerts automatically.
        for bill in data.upcomingBills where bill.isOverdue || bill.daysUntilDue <= 5 {
            let days = bill.daysUntilDue
            let title: String
            if bill.isOverdue {
                title = "\(bill.name) is overdue"
            } else if days == 0 {
                title = "\(bill.name) is due today"
            } else {
                title = "\(bill.name) due in \(days) day\(days == 1 ? "" : "s")"
            }

            items.append(HomeAlert(
                id: "bill-\(bill.id ?? bill.name)",
                symbol: "exclamationmark.triangle.fill",
                tint: data.color(for: bill),
                title: title,
                subtitle: "\(Money.format(bill.amountCents)) · View bill",
                bill: bill
            ))
        }

        return items
    }

    private var alertsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionLabel("Alerts")

            let items = alertItems
            if items.isEmpty {
                Text("You're all caught up. Bill reminders and budget warnings will appear here.")
                    .font(.system(size: 14))
                    .foregroundStyle(Theme.darkTextSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .darkCard()
            } else {
                ForEach(items) { item in
                    Button {
                        if let bill = item.bill {
                            selectedBill = bill
                        } else if let stored = item.stored {
                            Task { await data.dismiss(stored) }
                        }
                    } label: {
                        AlertCard(symbol: item.symbol, tint: item.tint, title: item.title, subtitle: item.subtitle)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    // MARK: - Monthly Budget

    private var budgetCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionLabel("Monthly Budget")

            if data.budgetTotalCents == 0 {
                Text("Set your monthly income to see how much you have left to spend.")
                    .font(.system(size: 16))
                    .foregroundStyle(Theme.white)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 4)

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
                Text("\(Money.format(data.remainingCents)) remaining")
                    .font(.system(size: 30, weight: .bold))
                    .foregroundStyle(Theme.white)
                    .padding(.top, 4)

                Text("of \(Money.format(data.budgetTotalCents)) monthly budget")
                    .font(.system(size: 14))
                    .foregroundStyle(Theme.darkTextSecondary)

                ProgressBar(fraction: data.spentFraction, tint: data.budgetStatusColor)
                    .padding(.top, 8)

                Text("\(Int((data.spentFraction * 100).rounded()))% spent · \(UserProfile.daysLeftInMonth) days left")
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.darkTextSecondary)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .darkCard()
    }

    // MARK: - Upcoming

    private var upcomingCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                SectionLabel("Upcoming")
                Spacer()
                Button {
                    isAddingBill = true
                } label: {
                    Label("Add bill", systemImage: "plus")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Theme.blue)
                        .frame(minHeight: 32)
                }
                .buttonStyle(.plain)
            }
            .padding(.bottom, 8)

            let bills = Array(data.upcomingBills.prefix(4))
            if bills.isEmpty {
                Text("No upcoming bills yet. Add your electric, internet, and other bills to track due dates here.")
                    .font(.system(size: 14))
                    .foregroundStyle(Theme.darkTextSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.vertical, 8)
            } else {
                ForEach(bills) { bill in
                    Button {
                        selectedBill = bill
                    } label: {
                        UpcomingRow(
                            symbol: bill.utilityType?.symbol ?? "doc.text",
                            tint: data.color(for: bill),
                            title: bill.name,
                            subtitle: dueLabel(for: bill),
                            amount: Money.format(bill.amountCents)
                        )
                    }
                    .buttonStyle(.plain)

                    if bill.id != bills.last?.id {
                        Divider()
                            .overlay(Theme.darkBorder)
                    }
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .darkCard()
    }

    private func dueLabel(for bill: Bill) -> String {
        if bill.isOverdue { return "Overdue · was due \(bill.dueDate.formatted(.dateTime.month(.abbreviated).day()))" }
        return "Due \(bill.dueDate.formatted(.dateTime.month(.abbreviated).day()))"
    }

    // MARK: - Utility Insight

    private var utilityInsight: String? {
        guard let percent = data.utilityTrendPercent, percent != 0 else { return nil }
        return "Utility spending is \(abs(percent))% \(percent < 0 ? "lower" : "higher") than last month."
    }

    private func insightCard(_ message: String) -> some View {
        let improving = (data.utilityTrendPercent ?? 0) <= 0
        let tint = improving ? Theme.green : Theme.orange

        return HStack(spacing: 12) {
            Image(systemName: "sparkles")
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(Theme.white)
                .frame(width: 40, height: 40)
                .background(tint, in: Circle())

            VStack(alignment: .leading, spacing: 4) {
                Text("Monthly insight")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Theme.white)

                Text(message)
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.darkTextSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 0)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(tint.opacity(0.22), in: RoundedRectangle(cornerRadius: 12))
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(tint, lineWidth: 1)
        )
    }
}

// MARK: - Components

/// Tinted alert card with a colored icon well and left accent border.
private struct AlertCard: View {
    let symbol: String
    let tint: Color
    let title: String
    let subtitle: String

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            Image(systemName: symbol)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(Theme.white)
                .frame(width: 32, height: 32)
                .background(tint, in: RoundedRectangle(cornerRadius: 8))

            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Theme.white)
                    .fixedSize(horizontal: false, vertical: true)

                Text(subtitle)
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.mediumGray)
            }

            Spacer(minLength: 0)
        }
        .padding(.vertical, 14)
        .padding(.horizontal, 14)
        .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
        .background(tint.opacity(0.22), in: RoundedRectangle(cornerRadius: 12))
        .overlay(alignment: .leading) {
            // Left accent border, clipped to the card's rounded shape.
            Rectangle()
                .fill(tint)
                .frame(width: 4)
        }
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }
}

/// Upcoming bill row with icon, due date, amount, and chevron.
private struct UpcomingRow: View {
    let symbol: String
    let tint: Color
    let title: String
    let subtitle: String
    let amount: String

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: symbol)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: 36, height: 36)
                .background(Theme.darkSurfaceElevated, in: Circle())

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
                .font(.system(size: 16, weight: .bold))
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

#Preview {
    HomeView()
        .environmentObject(DataManager())
        .preferredColorScheme(.dark)
}
