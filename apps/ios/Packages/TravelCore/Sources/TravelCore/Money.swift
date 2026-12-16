import Foundation

/// Decimal helpers shared by every calculation. All money in TravelCore is `Decimal`.
public enum Money {
    /// Number of fraction digits used for home-currency amounts.
    public static let homeScale = 2

    /// Rounds half-up (away from zero) to `scale` fraction digits.
    public static func round(_ value: Decimal, scale: Int = homeScale) -> Decimal {
        var input = value
        var result = Decimal()
        NSDecimalRound(&result, &input, scale, .plain)
        return result
    }

    /// Rounds toward negative infinity to `scale` fraction digits.
    static func floor(_ value: Decimal, scale: Int = homeScale) -> Decimal {
        var input = value
        var result = Decimal()
        NSDecimalRound(&result, &input, scale, .down)
        return result
    }

    /// The smallest representable home-currency step, e.g. 0.01.
    public static var minorUnit: Decimal {
        Decimal(sign: .plus, exponent: -homeScale, significand: 1)
    }

    public static func sum<S: Sequence>(_ values: S) -> Decimal where S.Element == Decimal {
        values.reduce(Decimal.zero, +)
    }
}

extension Decimal {
    var isPositive: Bool { self > .zero }
}
