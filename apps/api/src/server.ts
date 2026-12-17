import { readFileSync } from "node:fs";
import { timingSafeEqual } from "node:crypto";
import type { ServerConfig } from "./config";
import { buildPassJSON } from "./pass";
import { RateLimiter } from "./rateLimit";
import { parseBoardingPassRequest, ValidationError } from "./request";
import { buildPKPass, loadCredentials, SigningError } from "./sign";

export const MAX_BODY_BYTES = 16 * 1024;
const assetNames = ["icon.png", "icon@2x.png", "icon@3x.png", "logo.png", "logo@2x.png"];

export type ErrorCode =
    | "not_found"
    | "method_not_allowed"
    | "unauthorized"
    | "rate_limited"
    | "payload_too_large"
    | "unsupported_media_type"
    | "invalid_json"
    | "invalid_request"
    | "not_configured"
    | "signing_failed";

function error(status: number, code: ErrorCode, message: string, extra: Record<string, unknown> = {}, headers: HeadersInit = {}) {
    return Response.json({ error: code, message, ...extra }, { status, headers });
}

function loadAssets(): Record<string, Uint8Array> {
    const assets: Record<string, Uint8Array> = {};
    for (const name of assetNames) {
        try {
            assets[name] = new Uint8Array(readFileSync(new URL(`../assets/${name}`, import.meta.url)));
        } catch {
            // icon.png is required; checked below.
        }
    }
    return assets;
}

function keysMatch(expected: string, provided: string | null) {
    if (!provided) return false;
    const a = Buffer.from(expected);
    const b = Buffer.from(provided);
    return a.length === b.length && timingSafeEqual(a, b);
}

/**
 * Signs boarding passes. Nothing is stored and request bodies are never logged.
 * `clientIP` is resolved by the caller (Bun.serve) so the handler stays testable.
 */
export function createHandler(config: ServerConfig, assets = loadAssets()) {
    const limiter = new RateLimiter(config.rateLimit.max, config.rateLimit.windowMs);

    return async function handle(request: Request, clientIP = "unknown"): Promise<Response> {
        const url = new URL(request.url);

        if (url.pathname === "/health") {
            return Response.json({ ok: true, signing: config.signing ? "configured" : "not_configured" });
        }
        if (url.pathname !== "/v1/wallet/boarding-pass") return error(404, "not_found", "Not found");
        if (request.method !== "POST") return error(405, "method_not_allowed", "Use POST", {}, { Allow: "POST" });

        if (config.clientKey && !keysMatch(config.clientKey, request.headers.get("x-client-key"))) {
            return error(401, "unauthorized", "This app version can't create Wallet passes");
        }

        const ip = config.trustProxy ? (request.headers.get("x-forwarded-for")?.split(",")[0]?.trim() ?? clientIP) : clientIP;
        const retryAfter = limiter.check(ip);
        if (retryAfter > 0) {
            return error(429, "rate_limited", "Too many passes requested. Try again shortly.", { retryAfter }, { "Retry-After": String(retryAfter) });
        }

        if (!(request.headers.get("content-type") ?? "").toLowerCase().startsWith("application/json")) {
            return error(415, "unsupported_media_type", "Send JSON");
        }
        const declaredLength = Number(request.headers.get("content-length") ?? 0);
        if (declaredLength > MAX_BODY_BYTES) return error(413, "payload_too_large", "Request is too large");
        const bodyText = await request.text();
        if (Buffer.byteLength(bodyText) > MAX_BODY_BYTES) return error(413, "payload_too_large", "Request is too large");

        let body: unknown;
        try {
            body = JSON.parse(bodyText);
        } catch {
            return error(400, "invalid_json", "Body is not valid JSON");
        }

        let pass;
        try {
            pass = parseBoardingPassRequest(body);
        } catch (err) {
            if (err instanceof ValidationError) return error(422, "invalid_request", err.message, { field: err.field });
            throw err;
        }

        if (!config.signing || !assets["icon.png"]) {
            return error(503, "not_configured", "Wallet passes aren't available right now", {}, { "Retry-After": "3600" });
        }

        try {
            const credentials = loadCredentials(config.signing);
            const data = buildPKPass(buildPassJSON(pass, config.signing), assets, credentials);
            return new Response(new Blob([data.slice().buffer as ArrayBuffer]), {
                status: 200,
                headers: {
                    "Content-Type": "application/vnd.apple.pkpass",
                    "Content-Disposition": `attachment; filename="boarding-pass.pkpass"`,
                    "Cache-Control": "no-store"
                }
            });
        } catch (err) {
            if (err instanceof SigningError) {
                console.error(`[wallet] signing failed: ${err.message}`);
                return error(503, "signing_failed", "Wallet passes aren't available right now", {}, { "Retry-After": "600" });
            }
            throw err;
        }
    };
}
