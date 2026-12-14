import { test } from "node:test";
import assert from "node:assert/strict";
import * as fns from "./index";

type Handler = (req: unknown, res: unknown) => Promise<void> | void;

/** Calls a callable function the way the network would, without an App Check token. */
async function callWithoutAppCheck(fn: unknown): Promise<number> {
  let status = 0;
  const headers: Record<string, string> = { "content-type": "application/json" };
  const req = {
    method: "POST", headers, body: { data: {} }, rawBody: Buffer.from('{"data":{}}'),
    header: (n: string) => headers[n.toLowerCase()], get: (n: string) => headers[n.toLowerCase()],
  };
  await new Promise<void>((resolve) => {
    const res = {
      status(s: number) { status = s; return res; },
      set() { return res; }, setHeader() { return res; }, getHeader() { return undefined; },
      send() { resolve(); return res; }, json() { resolve(); return res; }, end() { resolve(); return res; },
      on() { return res; },
    };
    void (fn as Handler)(req, res);
  });
  return status;
}

test("callable functions reject requests that don't come from the genuine app (App Check)", async () => {
  for (const name of ["inviteStaff", "unlockWithPin", "setMyPin", "squareConnectUrl", "squareSyncNow", "requestPasswordEmail"] as const) {
    assert.equal(await callWithoutAppCheck(fns[name]), 401, name);
  }
});
