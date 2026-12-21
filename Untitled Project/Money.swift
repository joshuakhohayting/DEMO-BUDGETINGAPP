import Foundation

/// Money helpers. Every amount in the app and in Firestore is a whole number of cents stored as `Int`,
/// so 2167 means $21.67 and arithmetic never suffers floating-point drift.
enum Money {
    /// Formats cents as US currency, e.g. 2167 → "$21.67". Whole-dollar amounts drop the ".00"
    /// (520000 → "$5,200") unless `alwaysShowCents` is set.
    static func format(_ cents: Int, alwaysShowCents: Bool = false) -> String {
        let amount = Decimal(cents) / 100
        let fractionDigits = (alwaysShowCents || cents % 100 != 0) ? 2 : 0
        return amount.formatted(.currency(code: "USD").precision(.fractionLength(fractionDigits)))
    }

    /// Parses user-typed dollars such as "5,200", "$21.67", or "21.6" into cents. Invalid input yields 0.
    static func cents(fromDollars text: String) -> Int {
        let cleaned = text.filter { $0.isNumber || $0 == "." }
        let parts = cleaned.split(separator: ".", maxSplits: 1, omittingEmptySubsequences: false)

        let dollars = parts.first.flatMap { Int($0) } ?? 0
        var cents = 0
        if parts.count > 1 {
            let fraction = String(parts[1].prefix(2)).padding(toLength: 2, withPad: "0", startingAt: 0)
            cents = Int(fraction) ?? 0
        }
        return dollars * 100 + cents
    }

    /// Converts cents to a decimal dollar value, e.g. 2167 → 21.67.
    static func dollars(_ cents: Int) -> Decimal {
        Decimal(cents) / 100
    }

    /// Cleans a dollar amount as the user types: groups thousands, allows one decimal point
    /// and at most two decimals. "520000" → "520,000", "21.675" → "21.67".
    static func formatWhileTyping(_ text: String) -> String {
        let cleaned = text.filter { $0.isNumber || $0 == "." }
        let parts = cleaned.split(separator: ".", maxSplits: 1, omittingEmptySubsequences: false)

        let integerDigits = parts.first.map(String.init) ?? ""
        let grouped = Int(integerDigits).map { $0.formatted(.number.grouping(.automatic)) } ?? ""

        guard parts.count > 1 else { return grouped }
        let fraction = String(parts[1].prefix(2))
        return (grouped.isEmpty ? "0" : grouped) + "." + fraction
    }
}
