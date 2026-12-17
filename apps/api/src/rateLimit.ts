/** Fixed-window rate limiter kept in memory. Enough for one instance; use a shared store when scaling out. */
export class RateLimiter {
    private hits = new Map<string, { count: number; resetAt: number }>();

    constructor(
        private readonly max: number,
        private readonly windowMs: number
    ) {}

    /** Returns 0 when allowed, otherwise seconds until the client may retry. */
    check(key: string, now = Date.now()): number {
        const entry = this.hits.get(key);
        if (!entry || entry.resetAt <= now) {
            this.hits.set(key, { count: 1, resetAt: now + this.windowMs });
            if (this.hits.size > 10_000) this.sweep(now);
            return 0;
        }
        if (entry.count >= this.max) return Math.max(1, Math.ceil((entry.resetAt - now) / 1000));
        entry.count += 1;
        return 0;
    }

    private sweep(now: number) {
        for (const [key, entry] of this.hits) if (entry.resetAt <= now) this.hits.delete(key);
    }
}
