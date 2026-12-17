import { loadConfig } from "./config";
import { createHandler } from "./server";

const config = loadConfig();
const handle = createHandler(config);

if (!config.signing) {
    console.warn(`[wallet] signing not configured, missing: ${config.missing.join(", ")}`);
}

const server = Bun.serve({
    port: config.port,
    async fetch(request, server) {
        const started = performance.now();
        let response: Response;
        try {
            response = await handle(request, server.requestIP(request)?.address ?? "unknown");
        } catch (err) {
            console.error("[wallet] unexpected error", err instanceof Error ? err.message : err);
            response = Response.json({ error: "signing_failed", message: "Something went wrong" }, { status: 500 });
        }
        // Log only the route, status and timing. Never the body: it contains personal data.
        console.log(`${request.method} ${new URL(request.url).pathname} ${response.status} ${Math.round(performance.now() - started)}ms`);
        return response;
    }
});

console.log(`Wallet signing service on http://localhost:${server.port}`);
