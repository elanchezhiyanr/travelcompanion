import { existsSync, readFileSync } from "node:fs";

export type SigningConfig = {
    passTypeIdentifier: string;
    teamIdentifier: string;
    organizationName: string;
    certificatePem: string;
    privateKeyPem: string;
    privateKeyPassphrase?: string;
    wwdrCertificatePem: string;
};

export type ServerConfig = {
    port: number;
    /** Null when signing credentials are missing: the service answers 503 not_configured. */
    signing: SigningConfig | null;
    missing: string[];
    clientKey?: string;
    rateLimit: { max: number; windowMs: number };
    trustProxy: boolean;
};

type Env = Record<string, string | undefined>;

/** Accepts PEM text, or a path to a PEM file. */
function readPem(value: string | undefined): string | undefined {
    if (!value) return undefined;
    if (value.includes("-----BEGIN")) return value.replace(/\\n/g, "\n");
    return existsSync(value) ? readFileSync(value, "utf8") : undefined;
}

export function loadConfig(env: Env = process.env): ServerConfig {
    const required = {
        PASS_TYPE_IDENTIFIER: env.PASS_TYPE_IDENTIFIER,
        TEAM_IDENTIFIER: env.TEAM_IDENTIFIER,
        PASS_CERTIFICATE_PEM: readPem(env.PASS_CERTIFICATE_PEM),
        PASS_PRIVATE_KEY_PEM: readPem(env.PASS_PRIVATE_KEY_PEM),
        WWDR_CERTIFICATE_PEM: readPem(env.WWDR_CERTIFICATE_PEM)
    };
    const missing = Object.entries(required)
        .filter(([, value]) => !value)
        .map(([key]) => key);

    const signing: SigningConfig | null =
        missing.length === 0
            ? {
                  passTypeIdentifier: required.PASS_TYPE_IDENTIFIER!,
                  teamIdentifier: required.TEAM_IDENTIFIER!,
                  organizationName: env.ORGANIZATION_NAME || "Travel Companion",
                  certificatePem: required.PASS_CERTIFICATE_PEM!,
                  privateKeyPem: required.PASS_PRIVATE_KEY_PEM!,
                  privateKeyPassphrase: env.PASS_PRIVATE_KEY_PASSPHRASE || undefined,
                  wwdrCertificatePem: required.WWDR_CERTIFICATE_PEM!
              }
            : null;

    return {
        port: Number(env.PORT) || 3001,
        signing,
        missing,
        clientKey: env.CLIENT_KEY || undefined,
        rateLimit: {
            max: Number(env.RATE_LIMIT_MAX) || 20,
            windowMs: (Number(env.RATE_LIMIT_WINDOW_SECONDS) || 600) * 1000
        },
        trustProxy: env.TRUST_PROXY === "true"
    };
}
