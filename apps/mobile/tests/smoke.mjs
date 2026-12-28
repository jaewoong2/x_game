// Run against a disposable development API. Creates one new run and one choice.
import assert from "node:assert/strict";
import { randomUUID } from "node:crypto";
import { createApi, ApiError } from "../src/transport.ts";

const origin = process.env.DEADFEED_LOCAL_API ?? "http://127.0.0.1:8000";
assert.match(origin, /^http:\/\/(127\.0\.0\.1|localhost):\d+$/);
const api = createApi(origin);
const [item] = await api.list();
assert.ok(item, "Activate one case before the smoke test.");
const startId = randomUUID();
const { token, state } = await api.start(item.case_id, startId);
assert.equal(state.seq, 0);
assert.equal((await api.start(item.case_id, startId)).state.run_id, state.run_id);
const session = { origin, token, run_id: state.run_id };
assert.deepEqual(await api.load(session), state);
const [first] = state.choices;
assert.ok(first, "The first active case requires a choice on its first screen.");
const receipt = randomUUID();
const updated = await api.choose(session, first.id, state.seq, receipt);
assert.equal(updated.seq, 1);
assert.equal(updated.version, state.version);
assert.deepEqual(await api.choose(session, first.id, state.seq, receipt), updated);
await assert.rejects(
  api.choose(session, first.id, state.seq, randomUUID()),
  (e) => e instanceof ApiError && e.status === 409
);
assert.deepEqual(await api.load(session), updated);
assert.deepEqual(await api.advance(session, first.id, state.seq, receipt, true), { state: updated, changed: false });
assert.deepEqual(await api.advance(session, first.id, state.seq, randomUUID(), false), { state: updated, changed: true });
assert.throws(() => api.load({ ...session, origin: "http://localhost:11" }));
console.log("PASS · list, start, resume, choose, replay, stale, refresh, origin");
