import Foundation
import SwiftUI
import TravelCore

enum Format {
    static func money(_ amount: Decimal, _ currency: String) -> String {
        amount.formatted(.currency(code: currency).presentation(.narrow))
    }

    static func money(_ amount: Decimal?, _ currency: String, missing: String = "Needs rate") -> String {
        guard let amount else { return missing }
        return money(amount, currency)
    }

    /// "1 THB = ₹2.4310"
    static func rate(_ rate: Decimal, foreign: String, home: String) -> String {
        let value = rate.formatted(.currency(code: home).presentation(.narrow).precision(.fractionLength(4)))
        return "1 \(foreign) = \(value)"
    }

    static func number(_ value: Decimal, fractionDigits: Int = 2) -> String {
        value.formatted(.number.precision(.fractionLength(0...fractionDigits)))
    }

    static func currencyName(_ code: String) -> String {
        Locale.current.localizedString(forCurrencyCode: code) ?? code
    }

    static func dateRange(_ start: Date, _ end: Date?) -> String {
        guard let end else { return start.formatted(date: .abbreviated, time: .omitted) }
        return (start..<max(end, start)).formatted(.interval.day().month(.abbreviated).year())
    }
}

/// Parses user-entered amounts with the current locale's decimal separator.
enum DecimalInput {
    static func parse(_ text: String) -> Decimal? {
        let trimmed = text.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return nil }
        let separator = Locale.current.decimalSeparator ?? "."
        let grouping = Locale.current.groupingSeparator ?? ","
        let normalized = trimmed
            .replacingOccurrences(of: grouping, with: "")
            .replacingOccurrences(of: separator, with: ".")
        return Decimal(string: normalized, locale: Locale(identifier: "en_US_POSIX"))
    }

    static func string(_ value: Decimal?) -> String {
        guard let value else { return "" }
        return value.formatted(.number.grouping(.never).precision(.fractionLength(0...6)))
    }
}

extension PaymentMethod {
    var title: String { self == .card ? "Card" : "Cash" }
    var symbol: String { self == .card ? "creditcard.fill" : "banknote.fill" }
}

extension SplitMethod {
    var title: String {
        switch self {
        case .equal: "Equally"
        case .exact: "Exact amounts"
        case .shares: "Shares"
        case .percent: "Percent"
        }
    }
}

extension ConversionQuality {
    /// A short label shown next to non-exact conversions.
    var badge: String? {
        switch self {
        case .exact: nil
        case .estimated: "Estimated rate"
        case .manual: "Manual rate"
        case .needsRate: "Needs rate"
        }
    }
}

enum Theme {
    static let radius: CGFloat = 10
}

/// Common currencies first, then every ISO currency.
enum Currencies {
    static let common = ["INR", "USD", "EUR", "GBP", "THB", "JPY", "SGD", "AED", "MYR", "IDR", "VND", "LKR", "NPR", "AUD", "CHF", "KRW"]

    static var all: [String] {
        let iso = Locale.commonISOCurrencyCodes.filter { !common.contains($0) }.sorted()
        return common + iso
    }
}
