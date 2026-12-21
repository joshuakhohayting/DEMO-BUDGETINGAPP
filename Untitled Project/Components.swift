import SwiftUI

/// Shared dark-mode building blocks used across screens.

// MARK: - Section Label

/// Uppercase section heading used above groups of cards.
struct SectionLabel: View {
    let text: String

    init(_ text: String) {
        self.text = text
    }

    var body: some View {
        Text(text.uppercased())
            .font(.system(size: 13, weight: .semibold))
            .tracking(0.6)
            .foregroundStyle(Theme.mediumGray)
    }
}

// MARK: - Progress Bar

/// Horizontal progress bar with a dark track.
struct ProgressBar: View {
    let fraction: Double
    let tint: Color

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Theme.darkSurfaceElevated)

                Capsule()
                    .fill(tint)
                    .frame(width: proxy.size.width * min(max(fraction, 0), 1))
            }
        }
        .frame(height: 10)
    }
}

// MARK: - Card Modifier

extension View {
    /// Dark navy card surface with a subtle border.
    func darkCard() -> some View {
        self
            .background(Theme.darkSurface, in: RoundedRectangle(cornerRadius: 12))
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(Theme.darkBorder, lineWidth: 1)
            )
    }

    /// Dark, 52pt-tall text input matching the design system's form fields.
    func inputField() -> some View {
        self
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

// MARK: - Form Label

/// Small semibold label shown above an input field.
struct FieldLabel: View {
    let text: String

    init(_ text: String) {
        self.text = text
    }

    var body: some View {
        Text(text)
            .font(.system(size: 14, weight: .semibold))
            .foregroundStyle(Theme.mediumGray)
    }
}

// MARK: - Large Number Field

/// Large labeled number input (22pt text, 60pt tall) used by the Utilities calculator and Settings › Home & energy.
struct LargeNumberField: View {
    let label: String
    @Binding var text: String
    var prompt = "0"
    var prefix: String?
    var suffix: String?
    var allowsDecimal = true
    /// Optional custom cleanup applied as the user types, e.g. `Money.formatWhileTyping`.
    var format: (@MainActor (String) -> String)?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(label)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(Theme.mediumGray)

            HStack(spacing: 6) {
                if let prefix {
                    Text(prefix)
                }

                TextField("", text: $text, prompt: Text(prompt).foregroundStyle(Theme.darkTextSecondary))
                    .keyboardType(allowsDecimal ? .decimalPad : .numberPad)
                    .accessibilityLabel(label)
                    .onChange(of: text) { _, newValue in
                        let cleaned = format?(newValue) ?? sanitize(newValue)
                        if cleaned != newValue {
                            text = cleaned
                        }
                    }

                if let suffix {
                    Text(suffix)
                        .foregroundStyle(Theme.darkTextSecondary)
                }
            }
            .font(.system(size: 22, weight: .semibold))
            .foregroundStyle(Theme.white)
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity, minHeight: 60, alignment: .leading)
            .background(Theme.darkSurfaceElevated, in: RoundedRectangle(cornerRadius: 10))
            .overlay(
                RoundedRectangle(cornerRadius: 10)
                    .stroke(Theme.darkBorder, lineWidth: 1)
            )
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// Keeps only digits and, when decimals are allowed, a single decimal point.
    private func sanitize(_ text: String) -> String {
        var hasDecimalPoint = false
        return text.filter { character in
            if character.isASCII && character.isNumber { return true }
            if character == ".", allowsDecimal, !hasDecimalPoint {
                hasDecimalPoint = true
                return true
            }
            return false
        }
    }
}

// MARK: - Error Text

/// Red validation message shown under an invalid field.
struct ErrorText: View {
    let text: String

    init(_ text: String) {
        self.text = text
    }

    var body: some View {
        Text(text)
            .font(.system(size: 14, weight: .medium))
            .foregroundStyle(Theme.red)
            .fixedSize(horizontal: false, vertical: true)
    }
}

// MARK: - Buttons

/// Full-width filled button, 52pt tall. Navy is the default primary; blue is the emphasized variant.
struct PrimaryButton: View {
    enum Style {
        case navy, blue

        var fill: Color {
            switch self {
            case .navy: Theme.navy
            case .blue: Theme.blue
            }
        }
    }

    let title: String
    var style: Style = .navy
    var isEnabled = true
    var isLoading = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack {
                Text(title)
                    .font(.system(size: 17, weight: .semibold))
                    .opacity(isLoading ? 0 : 1)

                if isLoading {
                    ProgressView()
                        .tint(Theme.white)
                }
            }
            .foregroundStyle(Theme.white)
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(
                style.fill.opacity(isEnabled ? 1 : 0.45),
                in: RoundedRectangle(cornerRadius: 12)
            )
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled || isLoading)
    }
}

/// Full-width blue-outlined secondary button, 52pt tall.
struct OutlineButton: View {
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(Theme.blue)
                .frame(maxWidth: .infinity, minHeight: 52)
                .background(Theme.darkBackground, in: RoundedRectangle(cornerRadius: 12))
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(Theme.blue, lineWidth: 1.5)
                )
        }
        .buttonStyle(.plain)
    }
}
