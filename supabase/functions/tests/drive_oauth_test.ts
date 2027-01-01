// Drive connection without a database or Google: the Supabase calls the
// handler makes are answered by a small local server and a stand-in client.
//   cd supabase/functions && deno test -A tests/drive_oauth_test.ts

import { assertEquals } from "jsr:@std/assert@1";
import type { SupabaseClient } from "npm:@supabase/supabase-js@2.49.4";
import { appLink, createOAuthHandler, OAuthDeps, signState } from "../_shared/oauth_core.ts";
import type { DriveApi } from "../_shared/drive.ts";

const secret = "test-secret";
const stored: Array<Record<string, unknown>> = [];

/** Members and choirs as the callback reads them. */
const admin = {
  from: (table: string) => {
    const where: Record<string, string> = {};
    const q = {
      select: () => q,
      eq: (k: string, v: string) => ((where[k] = v), q),
      maybeSingle: () =>
        Promise.resolve({
          data: table === "choirs"
            ? { name: "Agora" }
            : { role: where.user_id === "sef" ? "conductor" : "singer" },
        }),
    };
    return q;
  },
  rpc: (_: string, args: Record<string, unknown>) => {
    stored.push(args);
    return Promise.resolve({ error: null });
  },
} as unknown as SupabaseClient;

const drive = new Proxy({}, {
  get: () => () => Promise.resolve("folder"),
}) as unknown as DriveApi;

const handler = (more: Partial<OAuthDeps> = {}) =>
  createOAuthHandler({
    supabaseUrl: "http://127.0.0.1:1",
    anonKey: "anon",
    admin,
    clientId: "cid",
    clientSecret: "cs",
    stateSecret: secret,
    redirectUri: "https://vocalart.app/drive-izin",
    exchange: () => Promise.resolve({ refresh: "r", access: "a", email: "koro@gmail.com" }),
    driveWith: () => drive,
    now: () => Date.now(),
    resultUrl: "https://site.test/drive.html",
    ...more,
  });

const state = (more: Record<string, unknown> = {}) =>
  signState(secret, { c: "c1", u: "sef", exp: Date.now() + 60000, ...more } as never);

async function back(query: string, more: Partial<OAuthDeps> = {}) {
  const res = await handler(more)(
    new Request(`http://local/functions/v1/drive-oauth/callback?${query}`),
  );
  await res.body?.cancel();
  return [res.status, res.headers.get("location")];
}

Deno.test("an app that asked for it gets its own link, and no page", async () => {
  const s = await state({ a: 1 });
  stored.length = 0;
  assertEquals(await back(`code=good&state=${s}`), [303, `${appLink}?durum=ok`]);
  assertEquals(stored.length, 1);
  assertEquals(stored[0].email, "koro@gmail.com");
});

Deno.test("an older app still ends on the site's page", async () => {
  assertEquals(
    await back(`code=good&state=${await state()}`),
    [303, "https://site.test/drive.html?durum=ok"],
  );
});

Deno.test("every way it can fail returns to the app that started it", async () => {
  const s = await state({ a: 1 });
  const app = (outcome: string) => [303, `${appLink}?durum=${outcome}`];
  stored.length = 0;
  assertEquals(await back(`error=access_denied&state=${s}`), app("iptal"));
  assertEquals(await back(`state=${s}`), app("sure"));
  assertEquals(
    await back(`code=good&state=${await state({ a: 1, exp: Date.now() - 1 })}`),
    app("sure"),
  );
  assertEquals(await back(`code=good&state=${await state({ a: 1, u: "ece" })}`), app("yetki"));
  assertEquals(
    await back(`code=good&state=${s}`, {
      exchange: () => Promise.resolve({ refresh: "", access: "a", email: "x" }),
    }),
    app("izin"),
  );
  assertEquals(
    await back(`code=good&state=${s}`, {
      exchange: () => Promise.reject(new Error("google code 400")),
    }),
    app("hata"),
  );
  assertEquals(stored.length, 0);
});

Deno.test("a changed state is not believed, not even about the app", async () => {
  const s = await state({ a: 1 });
  stored.length = 0;
  const page = [303, "https://site.test/drive.html?durum=sure"];
  assertEquals(await back(`code=good&state=${s}x`), page);
  assertEquals(await back(`error=access_denied&state=${s}x`), page);
  assertEquals(await back("code=good"), page);
  assertEquals(stored.length, 0);
});

Deno.test("start: Google is given the registered address; only the flag is taken from the app", async () => {
  // Who is signed in, and whether they conduct the choir.
  const supabase = Deno.serve({ port: 0, onListen: () => {} }, (req) => {
    const path = new URL(req.url).pathname;
    if (path.endsWith("/auth/v1/user")) return Response.json({ id: "sef", aud: "authenticated" });
    if (path.endsWith("/rpc/is_conductor")) return Response.json(true);
    return new Response(null, { status: 404 });
  });
  try {
    const start = async (body: Record<string, unknown>) => {
      const res = await handler({ supabaseUrl: `http://127.0.0.1:${supabase.addr.port}` })(
        new Request("http://local/drive-oauth/start", {
          method: "POST",
          headers: { authorization: "Bearer t", "content-type": "application/json" },
          body: JSON.stringify({ choirId: "c1", ...body }),
        }),
      );
      assertEquals(res.status, 200);
      return new URL((await res.json()).url);
    };
    const consent = await start({ app: true });
    assertEquals(consent.hostname, "accounts.google.com");
    assertEquals(consent.searchParams.get("redirect_uri"), "https://vocalart.app/drive-izin");
    assertEquals(
      await back(`code=good&state=${consent.searchParams.get("state")}`),
      [303, `${appLink}?durum=ok`],
    );
    // Anything but true is an older app, or somebody trying their luck.
    for (const app of [undefined, "https://evil.test", 1]) {
      const url = await start({ app });
      assertEquals(
        await back(`code=good&state=${url.searchParams.get("state")}`),
        [303, "https://site.test/drive.html?durum=ok"],
      );
    }
  } finally {
    await supabase.shutdown();
  }
});
