import type { BoardingPassRequest } from "./request";
import type { SigningConfig } from "./config";

type Field = { key: string; label: string; value: string; textAlignment?: string; changeMessage?: string };

const DAY_MS = 24 * 60 * 60 * 1000;

function field(key: string, label: string, value: string | undefined, extra: Partial<Field> = {}): Field[] {
    return value ? [{ key, label, value, ...extra }] : [];
}

/** Builds pass.json for an Apple Wallet boarding pass. */
export function buildPassJSON(request: BoardingPassRequest, config: SigningConfig, now = new Date()) {
    const flightDay = new Date(`${request.flightDate}T00:00:00Z`);
    const departure = request.departureTime ? new Date(request.departureTime) : undefined;
    // Wallet greys the pass out after this. Keep it a day past departure for delays.
    const expiration = new Date((departure ?? new Date(flightDay.getTime() + DAY_MS)).getTime() + DAY_MS);
    const dateLabel = flightDay.toLocaleDateString("en-GB", {
        weekday: "short",
        day: "numeric",
        month: "short",
        year: "numeric",
        timeZone: "UTC"
    });

    return {
        formatVersion: 1,
        passTypeIdentifier: config.passTypeIdentifier,
        teamIdentifier: config.teamIdentifier,
        serialNumber: request.serialNumber,
        organizationName: config.organizationName,
        description: `Boarding pass ${request.flightNumber}, ${request.origin.code} to ${request.destination.code}`,
        logoText: request.airline.name,
        foregroundColor: "rgb(246, 243, 236)",
        backgroundColor: "rgb(22, 33, 43)",
        labelColor: "rgb(150, 205, 186)",
        ...(departure ? { relevantDate: departure.toISOString() } : {}),
        expirationDate: expiration.toISOString(),
        sharingProhibited: true,
        barcodes: [
            {
                format: request.barcode.format,
                message: request.barcode.message,
                messageEncoding: "iso-8859-1",
                ...(request.barcode.altText ? { altText: request.barcode.altText } : {})
            }
        ],
        boardingPass: {
            transitType: "PKTransitTypeAir",
            headerFields: [
                ...field("gate", "GATE", request.gate, { changeMessage: "Gate changed to %@" }),
                ...field("seat", "SEAT", request.seat, { changeMessage: "Seat changed to %@" })
            ],
            primaryFields: [
                { key: "origin", label: request.origin.city.toUpperCase(), value: request.origin.code },
                { key: "destination", label: request.destination.city.toUpperCase(), value: request.destination.code }
            ],
            secondaryFields: [
                { key: "passenger", label: "PASSENGER", value: request.passengerName },
                { key: "flight", label: "FLIGHT", value: request.flightNumber },
                { key: "date", label: "DATE", value: dateLabel, textAlignment: "PKTextAlignmentRight" }
            ],
            auxiliaryFields: [
                ...(request.boardingTime
                    ? [{ key: "boards", label: "BOARDS", value: request.boardingTime, dateStyle: "PKDateStyleNone", timeStyle: "PKDateStyleShort", ignoresTimeZone: false }]
                    : []),
                ...field("group", "GROUP", request.boardingGroup),
                ...field("cabin", "CLASS", request.cabin),
                ...field("terminal", "TERMINAL", request.terminal),
                ...field("sequence", "SEQ", request.sequence)
            ],
            backFields: [
                ...field("booking", "Booking reference", request.bookingReference),
                ...field("ticket", "Ticket number", request.ticketNumber),
                ...field("frequentFlyer", "Frequent flyer", request.frequentFlyer),
                ...field("airline", "Airline", `${request.airline.name} (${request.airline.code})`),
                ...(request.selectee
                    ? field("screening", "Security", "Selected for additional screening (SSSS). Allow extra time at security.")
                    : []),
                field("note", "About this pass", "Created by Travel Companion from your airline's boarding pass barcode. Check gate and times with your airline.")[0]!
            ]
        },
        generatedAt: now.toISOString()
    };
}
