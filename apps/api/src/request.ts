/** The body the iOS app sends to POST /v1/wallet/boarding-pass. Mirrors TravelCore's WalletPassRequest. */
export type BarcodeFormat = "PKBarcodeFormatPDF417" | "PKBarcodeFormatAztec" | "PKBarcodeFormatQR" | "PKBarcodeFormatCode128";

export type BoardingPassRequest = {
    version: 1;
    serialNumber: string;
    barcode: { message: string; format: BarcodeFormat; altText?: string };
    passengerName: string;
    airline: { code: string; name: string };
    flightNumber: string;
    origin: { code: string; city: string };
    destination: { code: string; city: string };
    /** Calendar day of the flight, YYYY-MM-DD. */
    flightDate: string;
    departureTime?: string;
    boardingTime?: string;
    seat?: string;
    cabin?: string;
    sequence?: string;
    bookingReference?: string;
    ticketNumber?: string;
    frequentFlyer?: string;
    gate?: string;
    terminal?: string;
    boardingGroup?: string;
    selectee?: boolean;
};

export class ValidationError extends Error {
    constructor(
        readonly field: string,
        message: string
    ) {
        super(message);
    }
}

const formats: BarcodeFormat[] = ["PKBarcodeFormatPDF417", "PKBarcodeFormatAztec", "PKBarcodeFormatQR", "PKBarcodeFormatCode128"];
const optionalText = [
    "seat",
    "cabin",
    "sequence",
    "bookingReference",
    "ticketNumber",
    "frequentFlyer",
    "gate",
    "terminal",
    "boardingGroup"
] as const;

/** Printable ASCII only: BCBP is ASCII, and Code 128 cannot carry anything else. */
const printableAscii = /^[\x20-\x7E]+$/;

function isRecord(value: unknown): value is Record<string, unknown> {
    return typeof value === "object" && value !== null && !Array.isArray(value);
}

function text(source: Record<string, unknown>, field: string, path: string, max: number, required: boolean): string | undefined {
    const value = source[field];
    if (value === undefined || value === null || value === "") {
        if (required) throw new ValidationError(path, `${path} is required`);
        return undefined;
    }
    if (typeof value !== "string") throw new ValidationError(path, `${path} must be a string`);
    const trimmed = value.trim();
    if (required && trimmed.length === 0) throw new ValidationError(path, `${path} is required`);
    if (trimmed.length > max) throw new ValidationError(path, `${path} must be at most ${max} characters`);
    return trimmed || undefined;
}

function isoDateTime(source: Record<string, unknown>, field: string): string | undefined {
    const value = text(source, field, field, 40, false);
    if (value === undefined) return undefined;
    // Wallet needs a full timestamp with a time zone.
    if (!/^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}(:\d{2}(\.\d+)?)?(Z|[+-]\d{2}:\d{2})$/.test(value) || Number.isNaN(Date.parse(value))) {
        throw new ValidationError(field, `${field} must be an ISO 8601 date-time with a time zone`);
    }
    return value;
}

function place(source: Record<string, unknown>, field: "origin" | "destination") {
    const value = source[field];
    if (!isRecord(value)) throw new ValidationError(field, `${field} is required`);
    const code = text(value, "code", `${field}.code`, 3, true)!.toUpperCase();
    if (!/^[A-Z]{3}$/.test(code)) throw new ValidationError(`${field}.code`, `${field}.code must be a 3-letter airport code`);
    return { code, city: text(value, "city", `${field}.city`, 64, false) ?? code };
}

export function parseBoardingPassRequest(body: unknown): BoardingPassRequest {
    if (!isRecord(body)) throw new ValidationError("body", "Body must be a JSON object");
    if (body.version !== 1) throw new ValidationError("version", "Unsupported request version");

    const serialNumber = text(body, "serialNumber", "serialNumber", 64, true)!;
    if (!/^[A-Za-z0-9-]{8,64}$/.test(serialNumber)) {
        throw new ValidationError("serialNumber", "serialNumber must be 8–64 letters, digits or hyphens");
    }

    if (!isRecord(body.barcode)) throw new ValidationError("barcode", "barcode is required");
    const barcodeSource = body.barcode;
    const rawMessage = barcodeSource.message;
    if (typeof rawMessage !== "string" || rawMessage.length === 0) {
        throw new ValidationError("barcode.message", "barcode.message is required");
    }
    // The message is the exact barcode text: never trim it, spaces are field padding.
    if (rawMessage.length > 512) throw new ValidationError("barcode.message", "barcode.message is too long");
    if (!printableAscii.test(rawMessage)) {
        throw new ValidationError("barcode.message", "barcode.message must be printable ASCII");
    }
    const format = barcodeSource.format;
    if (typeof format !== "string" || !formats.includes(format as BarcodeFormat)) {
        throw new ValidationError("barcode.format", "barcode.format is not supported by Wallet");
    }

    if (!isRecord(body.airline)) throw new ValidationError("airline", "airline is required");
    const flightDate = text(body, "flightDate", "flightDate", 10, true)!;
    if (!/^\d{4}-\d{2}-\d{2}$/.test(flightDate) || Number.isNaN(Date.parse(`${flightDate}T00:00:00Z`))) {
        throw new ValidationError("flightDate", "flightDate must be YYYY-MM-DD");
    }

    const request: BoardingPassRequest = {
        version: 1,
        serialNumber,
        barcode: {
            message: rawMessage,
            format: format as BarcodeFormat,
            altText: text(barcodeSource, "altText", "barcode.altText", 64, false)
        },
        passengerName: text(body, "passengerName", "passengerName", 80, true)!,
        airline: {
            code: text(body.airline, "code", "airline.code", 3, true)!.toUpperCase(),
            name: text(body.airline, "name", "airline.name", 64, false) ?? ""
        },
        flightNumber: text(body, "flightNumber", "flightNumber", 12, true)!,
        origin: place(body, "origin"),
        destination: place(body, "destination"),
        flightDate,
        departureTime: isoDateTime(body, "departureTime"),
        boardingTime: isoDateTime(body, "boardingTime"),
        selectee: body.selectee === true
    };
    if (body.selectee !== undefined && typeof body.selectee !== "boolean") {
        throw new ValidationError("selectee", "selectee must be true or false");
    }
    for (const field of optionalText) {
        request[field] = text(body, field, field, 64, false);
    }
    if (!request.airline.name) request.airline.name = request.airline.code;
    return request;
}
