import { createHash } from "node:crypto";
import { zipSync } from "fflate";
import forge from "node-forge";
import type { SigningConfig } from "./config";

export class SigningError extends Error {}

type Credentials = { certificate: forge.pki.Certificate; key: forge.pki.PrivateKey; wwdr: forge.pki.Certificate };

let cached: { config: SigningConfig; credentials: Credentials } | undefined;

/** Parses and checks the signing credentials once per config. */
export function loadCredentials(config: SigningConfig, now = new Date()): Credentials {
    if (cached?.config === config) return cached.credentials;
    let certificate: forge.pki.Certificate;
    let wwdr: forge.pki.Certificate;
    let key: forge.pki.PrivateKey | null;
    try {
        certificate = forge.pki.certificateFromPem(config.certificatePem);
        wwdr = forge.pki.certificateFromPem(config.wwdrCertificatePem);
        key = config.privateKeyPassphrase
            ? forge.pki.decryptRsaPrivateKey(config.privateKeyPem, config.privateKeyPassphrase)
            : forge.pki.privateKeyFromPem(config.privateKeyPem);
    } catch {
        throw new SigningError("Signing credentials could not be read");
    }
    if (!key) throw new SigningError("Private key could not be decrypted");
    if (certificate.validity.notAfter < now) throw new SigningError("Pass certificate has expired");
    if (wwdr.validity.notAfter < now) throw new SigningError("WWDR certificate has expired");

    const credentials = { certificate, key, wwdr };
    cached = { config, credentials };
    return credentials;
}

const oid = (name: string): string => {
    const value = forge.pki.oids[name];
    if (!value) throw new SigningError(`Unknown OID ${name}`);
    return value;
};

const sha1 = (data: Uint8Array) => createHash("sha1").update(data).digest("hex");

/** Detached PKCS #7 signature of manifest.json, as Wallet requires. */
export function signManifest(manifest: Uint8Array, credentials: Credentials, now = new Date()): Uint8Array {
    const p7 = forge.pkcs7.createSignedData();
    p7.content = forge.util.createBuffer(Buffer.from(manifest).toString("binary"));
    p7.addCertificate(credentials.certificate);
    p7.addCertificate(credentials.wwdr);
    p7.addSigner({
        key: credentials.key as forge.pki.rsa.PrivateKey,
        certificate: credentials.certificate,
        digestAlgorithm: oid("sha256"),
        authenticatedAttributes: [
            { type: oid("contentType"), value: oid("data") },
            { type: oid("messageDigest") },
            // node-forge accepts a Date here although its types say string.
            { type: oid("signingTime"), value: now as unknown as string }
        ]
    });
    p7.sign({ detached: true });
    return new Uint8Array(Buffer.from(forge.asn1.toDer(p7.toAsn1()).getBytes(), "binary"));
}

/** Zips pass.json, images, manifest.json and signature into a .pkpass. */
export function buildPKPass(passJSON: object, assets: Record<string, Uint8Array>, credentials: Credentials, now = new Date()): Uint8Array {
    const files: Record<string, Uint8Array> = {
        "pass.json": new TextEncoder().encode(JSON.stringify(passJSON)),
        ...assets
    };
    const manifest = new TextEncoder().encode(
        JSON.stringify(Object.fromEntries(Object.entries(files).map(([name, data]) => [name, sha1(data)])))
    );
    let signature: Uint8Array;
    try {
        signature = signManifest(manifest, credentials, now);
    } catch {
        throw new SigningError("Signing failed");
    }
    return zipSync({ ...files, "manifest.json": manifest, signature }, { level: 6 });
}
