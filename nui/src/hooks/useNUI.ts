// Bridge from the React UI back into the Lua client.
// FiveM exposes `GetParentResourceName()` on the global scope at runtime;
// we declare it as ambient so TypeScript doesn't complain.

declare const GetParentResourceName: () => string;

const BROWSER_FALLBACK_RESOURCE = 'vzu_circuit_hack';

function resourceName(): string {
  try {
    return typeof GetParentResourceName === 'function'
      ? GetParentResourceName()
      : BROWSER_FALLBACK_RESOURCE;
  } catch {
    return BROWSER_FALLBACK_RESOURCE;
  }
}

/**
 * POST a JSON message to the Lua client. In dev (browser), this resolves to
 * `{}` so the UI can be exercised without FiveM running.
 */
export async function fetchNui<T = unknown>(action: string, data?: unknown): Promise<T> {
  // When running outside of FiveM (no NUI), short-circuit and return empty.
  if (typeof window === 'undefined' || !('invokeNative' in window)) {
    // No FiveM context; behave like a stub.
    return {} as T;
  }
  try {
    const res = await fetch(`https://${resourceName()}/${action}`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify(data ?? {}),
    });
    return (await res.json()) as T;
  } catch (err) {
    // eslint-disable-next-line no-console
    console.warn('[VZU] fetchNui failed', action, err);
    return {} as T;
  }
}
