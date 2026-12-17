import SwiftUI
import TravelCore

/// Display strings for a boarding pass leg, shared by the card, the detail screen and the gate view.
struct LegDisplay {
    let leg: BoardingPassLeg
    let date: Date?

    var airlineName: String { ReferenceData.airline(leg.operatingCarrier)?.name ?? leg.operatingCarrier }
    var from: Airport? { ReferenceData.airport(leg.fromAirport) }
    var to: Airport? { ReferenceData.airport(leg.toAirport) }
    var fromCity: String { from?.city ?? leg.fromAirport }
    var toCity: String { to?.city ?? leg.toAirport }
    var cabin: String? { ReferenceData.cabin(for: leg.compartmentCode) }
    var seat: String { leg.seat.isEmpty ? "—" : leg.seat }

    var dateText: String { date.map(Format.flightDay) ?? "—" }

    var classText: String {
        guard let code = leg.compartmentCode else { return "—" }
        return cabin.map { "\($0) (\(code))" } ?? String(code)
    }
}

extension Format {
    /// Flight dates are calendar days without a time zone, so they are always formatted in UTC.
    static func flightDay(_ date: Date) -> String {
        var style = Date.FormatStyle.dateTime.weekday(.abbreviated).day().month(.abbreviated)
        style.timeZone = .gmt
        return date.formatted(style)
    }

    static func flightDayLong(_ date: Date) -> String {
        var style = Date.FormatStyle.dateTime.weekday(.wide).day().month(.wide).year()
        style.timeZone = .gmt
        return date.formatted(style)
    }
}

struct PassCardView: View {
    let record: BoardingPassRecord

    var body: some View {
        if let pass = record.decoded, let leg = pass.legs.first {
            let display = LegDisplay(leg: leg, date: record.date(of: leg))
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .firstTextBaseline) {
                    Text(display.airlineName)
                        .font(.subheadline.weight(.semibold))
                    Text(leg.flightDesignator)
                        .font(.subheadline.monospaced())
                        .foregroundStyle(.secondary)
                    Spacer()
                    if pass.legs.contains(where: \.isSelectee) {
                        SelecteeBadge()
                    } else if pass.legs.count > 1 {
                        Text("\(pass.legs.count) flights")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                    }
                }

                RouteView(display: display, size: .card)

                HStack(alignment: .top) {
                    PassField(label: "Date", value: display.dateText)
                    Spacer()
                    PassField(label: "Seat", value: display.seat)
                    Spacer()
                    PassField(label: "Class", value: display.cabin ?? "—")
                    Spacer()
                    PassField(label: record.gate.isEmpty ? "Booking" : "Gate", value: record.gate.isEmpty ? leg.pnr : record.gate)
                }

                Text(pass.name.displayName)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            .padding(16)
            .background(.background.secondary, in: RoundedRectangle(cornerRadius: Theme.radius))
            .accessibilityElement(children: .combine)
        } else {
            Label("This pass couldn't be read", systemImage: "exclamationmark.triangle")
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(.background.secondary, in: RoundedRectangle(cornerRadius: Theme.radius))
        }
    }
}

struct RouteView: View {
    enum Size { case card, hero }

    let display: LegDisplay
    let size: Size

    var body: some View {
        HStack(alignment: .center, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(display.leg.fromAirport)
                    .font(.system(size: codeSize, weight: .bold, design: .rounded))
                Text(display.fromCity)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 4)
            HStack(spacing: 6) {
                Line()
                Image(systemName: "airplane")
                    .foregroundStyle(.tint)
                    .accessibilityHidden(true)
                Line()
            }
            .frame(maxWidth: 140)
            Spacer(minLength: 4)
            VStack(alignment: .trailing, spacing: 2) {
                Text(display.leg.toAirport)
                    .font(.system(size: codeSize, weight: .bold, design: .rounded))
                Text(display.toCity)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("From \(display.fromCity), \(display.leg.fromAirport), to \(display.toCity), \(display.leg.toAirport)")
    }

    private var codeSize: CGFloat { size == .card ? 30 : 40 }

    private struct Line: View {
        var body: some View {
            Rectangle()
                .fill(.quaternary)
                .frame(height: 1)
        }
    }
}

struct PassField: View {
    let label: String
    let value: String
    var alignment: HorizontalAlignment = .leading

    var body: some View {
        VStack(alignment: alignment, spacing: 2) {
            Text(label.uppercased())
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.secondary)
            Text(value)
                .font(.subheadline.weight(.semibold))
                .monospacedDigit()
                .lineLimit(1)
        }
        .accessibilityElement(children: .combine)
    }
}

struct SelecteeBadge: View {
    var body: some View {
        Label("SSSS", systemImage: "exclamationmark.shield.fill")
            .font(.caption.weight(.bold))
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .foregroundStyle(.white)
            .background(.orange, in: RoundedRectangle(cornerRadius: 6))
            .accessibilityLabel("Selected for additional security screening")
    }
}
