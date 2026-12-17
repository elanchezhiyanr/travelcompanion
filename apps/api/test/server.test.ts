import { describe, expect, test } from "bun:test";
import { createHash } from "node:crypto";
import { unzipSync } from "fflate";
import forge from "node-forge";
import type { ServerConfig, SigningConfig } from "../src/config";
import { loadConfig } from "../src/config";
import { parseBoardingPassRequest, ValidationError } from "../src/request";
import { createHandler, MAX_BODY_BYTES } from "../src/server";

function selfSigned(commonName: string, days = 30) {
    const keys = forge.pki.rsa.generateKeyPair(1024);
    const cert = forge.pki.createCertificate();
    cert.publicKey = keys.publicKey;
    cert.serialNumber = "01";
    cert.validity.notBefore = new Date(Date.now() - 86_400_000);
    cert.validity.notAfter = new Date(Date.now() + days * 86_400_000);
    const attrs = [{ name: "commonName", value: commonName }];
    cert.setSubject(attrs);
    cert.setIssuer(attrs);
    cert.sign(keys.privateKey, forge.md.sha256.create());
    return { cert: forge.pki.certificateToPem(cert), key: forge.pki.privateKeyToPem(keys.privateKey) };
}

const pass = selfSigned("Pass Type ID: pass.test");
const wwdr = selfSigned("Test WWDR");
const signing: SigningConfig = {
    passTypeIdentifier: "pass.test.travelcompanion",
    teamIdentifier: "TEAM123456",
    organizationName: "Travel Companion",
    certificatePem: pass.cert,
    privateKeyPem: pass.key,
    wwdrCertificatePem: wwdr.cert
};

function config(overrides: Partial<ServerConfig> = {}): ServerConfig {
    return { port: 0, signing, missing: [], rateLimit: { max: 100, windowMs: 60_000 }, trustProxy: false, ...overrides };
}

const assets = { "icon.png": new Uint8Array([137, 80, 78, 71]), "icon@2x.png": new Uint8Array([137, 80, 78, 71, 2]) };

const validBody = {
    version: 1,
    serialNumber: "7F3C2E10-6B1A-4C8E-9F00-000000000001-0",
    barcode: { message: "M1DESMARAIS/LUC       EABC123 YULFRAAC 0834 326J001A0025 100", format: "PKBarcodeFormatPDF417", altText: "ABC123" },
    passengerName: "Luc Desmarais",
    airline: { code: "AC", name: "Air Canada" },
    flightNumber: "AC 834",
    origin: { code: "YUL", city: "Montreal" },
    destination: { code: "FRA", city: "Frankfurt" },
    flightDate: "2026-11-22",
    departureTime: "2026-11-22T18:30:00-05:00",
    boardingTime: "2026-11-22T17:45:00-05:00",
    seat: "1A",
    cabin: "Business",
    gate: "52",
    selectee: true
};

function post(body: unknown, headers: Record<string, string> = {}) {
    const text = typeof body === "string" ? body : JSON.stringify(body);
    return new Request("http://localhost/v1/wallet/boarding-pass", {
        method: "POST",
        headers: { "content-type": "application/json", ...headers },
        body: text
    });
}

describe("signing", () => {
    test("returns a signed pkpass with a valid manifest", async () => {
        const handle = createHandler(config(), assets);
        const response = await handle(post(validBody));
        expect(response.status).toBe(200);
        expect(response.headers.get("content-type")).toBe("application/vnd.apple.pkpass");
        expect(response.headers.get("cache-control")).toBe("no-store");

        const files = unzipSync(new Uint8Array(await response.arrayBuffer()));
        expect(Object.keys(files).sort()).toEqual(["icon.png", "icon@2x.png", "manifest.json", "pass.json", "signature"]);

        const manifest = JSON.parse(new TextDecoder().decode(files["manifest.json"]));
        for (const name of ["pass.json", "icon.png", "icon@2x.png"]) {
            expect(manifest[name]).toBe(createHash("sha1").update(files[name]!).digest("hex"));
        }

        const signature = forge.pkcs7.messageFromAsn1(forge.asn1.fromDer(forge.util.createBuffer(Buffer.from(files.signature!).toString("binary"))));
        expect((signature as unknown as { certificates: unknown[] }).certificates.length).toBe(2);

        const json = JSON.parse(new TextDecoder().decode(files["pass.json"]));
        expect(json.passTypeIdentifier).toBe(signing.passTypeIdentifier);
        expect(json.serialNumber).toBe(validBody.serialNumber);
        expect(json.barcodes[0]).toEqual({
            format: "PKBarcodeFormatPDF417",
            message: validBody.barcode.message,
            messageEncoding: "iso-8859-1",
            altText: "ABC123"
        });
        expect(json.boardingPass.transitType).toBe("PKTransitTypeAir");
        expect(json.boardingPass.primaryFields.map((f: { value: string }) => f.value)).toEqual(["YUL", "FRA"]);
        expect(json.relevantDate).toBe(new Date(validBody.departureTime).toISOString());
        expect(json.boardingPass.backFields.some((f: { key: string }) => f.key === "screening")).toBe(true);
        expect(json.sharingProhibited).toBe(true);
    });

    test("keeps barcode padding exactly", () => {
        const parsed = parseBoardingPassRequest(validBody);
        expect(parsed.barcode.message).toBe(validBody.barcode.message);
    });
});

describe("validation", () => {
    const cases: [string, Record<string, unknown>, string][] = [
        ["unknown version", { version: 2 }, "version"],
        ["bad serial", { serialNumber: "short" }, "serialNumber"],
        ["non-ASCII barcode", { barcode: { message: "M1ÉLODIE", format: "PKBarcodeFormatQR" } }, "barcode.message"],
        ["Data Matrix", { barcode: { message: "M1X", format: "PKBarcodeFormatDataMatrix" } }, "barcode.format"],
        ["bad airport", { origin: { code: "Y1", city: "x" } }, "origin.code"],
        ["bad date", { flightDate: "22/11/2026" }, "flightDate"],
        ["time without zone", { departureTime: "2026-11-22T18:30:00" }, "departureTime"],
        ["missing passenger", { passengerName: "" }, "passengerName"],
        ["long gate", { gate: "x".repeat(65) }, "gate"]
    ];
    for (const [name, patch, field] of cases) {
        test(name, async () => {
            const response = await createHandler(config(), assets)(post({ ...validBody, ...patch }));
            expect(response.status).toBe(422);
            const body = await response.json();
            expect(body.error).toBe("invalid_request");
            expect(body.field).toBe(field);
        });
    }

    test("parser throws ValidationError", () => {
        expect(() => parseBoardingPassRequest("nope")).toThrow(ValidationError);
    });
});

describe("protocol errors", () => {
    test("invalid JSON", async () => {
        const response = await createHandler(config(), assets)(post("{not json"));
        expect(response.status).toBe(400);
        expect((await response.json()).error).toBe("invalid_json");
    });

    test("wrong content type", async () => {
        const request = new Request("http://localhost/v1/wallet/boarding-pass", { method: "POST", body: "x", headers: { "content-type": "text/plain" } });
        expect((await createHandler(config(), assets)(request)).status).toBe(415);
    });

    test("body too large", async () => {
        const response = await createHandler(config(), assets)(post({ ...validBody, padding: "x".repeat(MAX_BODY_BYTES) }));
        expect(response.status).toBe(413);
    });

    test("wrong method and route", async () => {
        const handle = createHandler(config(), assets);
        expect((await handle(new Request("http://localhost/v1/wallet/boarding-pass"))).status).toBe(405);
        expect((await handle(new Request("http://localhost/elsewhere"))).status).toBe(404);
    });

    test("client key required when configured", async () => {
        const handle = createHandler(config({ clientKey: "secret-key" }), assets);
        expect((await handle(post(validBody))).status).toBe(401);
        expect((await handle(post(validBody, { "x-client-key": "wrong" }))).status).toBe(401);
        expect((await handle(post(validBody, { "x-client-key": "secret-key" }))).status).toBe(200);
    });

    test("rate limit returns Retry-After", async () => {
        const handle = createHandler(config({ rateLimit: { max: 1, windowMs: 60_000 } }), assets);
        expect((await handle(post(validBody), "1.1.1.1")).status).toBe(200);
        const limited = await handle(post(validBody), "1.1.1.1");
        expect(limited.status).toBe(429);
        expect(Number(limited.headers.get("retry-after"))).toBeGreaterThan(0);
        expect((await handle(post(validBody), "2.2.2.2")).status).toBe(200);
    });

    test("not configured", async () => {
        const handle = createHandler(config({ signing: null }), assets);
        const response = await handle(post(validBody));
        expect(response.status).toBe(503);
        expect((await response.json()).error).toBe("not_configured");
        const health = await (await handle(new Request("http://localhost/health"))).json();
        expect(health.signing).toBe("not_configured");
    });

    test("expired certificate reports signing_failed", async () => {
        const expired = selfSigned("Expired", -1);
        const handle = createHandler(config({ signing: { ...signing, certificatePem: expired.cert, privateKeyPem: expired.key } }), assets);
        const response = await handle(post(validBody));
        expect(response.status).toBe(503);
        expect((await response.json()).error).toBe("signing_failed");
    });

    test("config reports missing credentials", () => {
        const loaded = loadConfig({ PASS_TYPE_IDENTIFIER: "pass.x" });
        expect(loaded.signing).toBeNull();
        expect(loaded.missing).toContain("PASS_CERTIFICATE_PEM");
    });
});
