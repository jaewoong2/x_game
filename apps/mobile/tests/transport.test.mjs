import assert from "node:assert/strict";
import { test } from "node:test";
import { ApiError, createApi } from "../src/transport.ts";

const session = { origin: "http://localhost:8000", run_id: "example", token: "fixture" };
const api = createApi(session.origin);
const submit = retry => api.advance(session, "button", 0, "same-request", retry);

function respond(t, ...responses) {
  const methods = [];
  t.mock.method(globalThis, "fetch", async (url, init) => {
    methods.push(init.method);
    assert.equal(url, session.origin + "/api/v1/runs/example" + (init.method === "POST" ? "/choices" : ""));
    if (init.method === "POST") {
      assert.deepEqual(JSON.parse(init.body), { choice_id: "button", expected_seq: 0, request_id: "same-request" });
    }
    const next = responses.shift();
    if (next instanceof Error) throw next;
    if (typeof next === "number") return new Response(null, { status: next });
    return Response.json(next);
  });
  return methods;
}

test("첫 성공은 추가 조회 없이 한 번만 보낸다", async t => {
  const methods = respond(t, { seq: 1 });
  assert.deepEqual(await submit(false), { state: { seq: 1 }, changed: false });
  assert.deepEqual(methods, ["POST"]);
});

test("응답 유실 뒤 같은 선택을 재전송하면 이전 영수증 대신 최신 장면을 연다", async t => {
  const methods = respond(t, new Error("offline"), { seq: 1 }, { seq: 2 });
  await assert.rejects(submit(false), /offline/);
  assert.deepEqual(await submit(true), { state: { seq: 2 }, changed: true });
  assert.deepEqual(methods, ["POST", "POST", "GET"]);
});

test("영수증이 현재 장면과 같으면 진행 변경 안내를 띄우지 않는다", async t => {
  respond(t, { seq: 1 }, { seq: 1 });
  assert.equal((await submit(true)).changed, false);
});

test("순번 충돌은 한 번만 재조회한다", async t => {
  const methods = respond(t, 409, { seq: 3 });
  assert.deepEqual(await submit(false), { state: { seq: 3 }, changed: true });
  assert.deepEqual(methods, ["POST", "GET"]);
});

test("재조회 실패는 과거 화면을 반환하지 않고 같은 요청으로 회복할 수 있다", async t => {
  const methods = respond(t, { seq: 1 }, 404, { seq: 1 }, { seq: 2 });
  await assert.rejects(submit(true), error => error instanceof ApiError && error.status === 404);
  assert.equal((await submit(true)).state.seq, 2);
  assert.deepEqual(methods, ["POST", "GET", "POST", "GET"]);
});

test("단서 조합과 순번을 전송하고 오답이면 그대로 다시 고를 수 있다", async t => {
  const proof = { mission_id: "m", note_ids: ["a", "b"] };
  const responses = [400, 200];
  t.mock.method(globalThis, "fetch", async (url, init) => {
    assert.equal(url, session.origin + "/api/v1/runs/example/proofs");
    assert.deepEqual(JSON.parse(init.body), { ...proof, expected_seq: 3, request_id: "proof-key" });
    return Response.json({ seq: 4 }, { status: responses.shift() });
  });
  const send = () => api.advance(session, proof, 3, "proof-key", false);
  await assert.rejects(send(), error => error instanceof ApiError && error.status === 400);
  assert.deepEqual(await send(), { state: { seq: 4 }, changed: false });
});
