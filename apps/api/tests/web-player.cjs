// node --test apps/api/tests/web-player.cjs
// 실제 앱 스크립트를 실행하되 네트워크와 브라우저 저장소는 테스트마다 격리한다.
const { test } = require("node:test");
const assert = require("node:assert/strict");
const { readFileSync } = require("node:fs");
const { runInNewContext } = require("node:vm");
const script = readFileSync(require.resolve("../web/app.js"), "utf8");
const slot = "deadfeed.preview.v1.demo";
const saved = { run_id: "first", token: "fake", version: 1, title: "사건" };
const cases = [{ case_id: "demo", title: "사건", version: 2, description: "소개" }];

function state(seq) {
  return {
    run_id: saved.run_id, title: saved.title, version: 1, case_id: "demo", seq,
    scene: { id: "current", title: "장면 " + seq, kind: "normal", body: "본문" },
    choices: [{ id: "next", label: "조사" }], posts: [], dms: [], missions: [], notes: [],
  };
}

async function player(initial, responses, { writable = true } = {}) {
  const storage = new Map();
  if (initial) storage.set(slot, JSON.stringify(initial));
  const calls = [];
  let focus;
  class Element {
    children = [];
    constructor(tag) { this.tag = tag; }
    append(...nodes) { this.children.push(...nodes); }
    replaceChildren(...nodes) { this.children = nodes; }
    addEventListener(type, handler) { this[type] = handler; }
    focus() { focus = this; }
    setAttribute() {}
    removeAttribute() {}
    scrollIntoView() {}
    *walk() { yield this; for (const child of this.children) yield* child.walk(); }
    querySelector(tag) { return [...this.walk()].find(n => n.tag === tag); }
  }
  const root = new Element("main"), notice = new Element("div");
  const elements = {
    "#screen": root, "#notice": notice, "#activity": new Element(), "#shelf": new Element("button"),
    "#art": { content: { cloneNode: () => new Element("svg") } },
  };
  elements["#shelf"].textContent = "사건 목록";
  runInNewContext(script, {
    document: { querySelector: id => elements[id], querySelectorAll: () => [], createElement: tag => new Element(tag) },
    window: { matchMedia: () => ({ matches: false }), scrollTo() {}, confirm: () => true },
    localStorage: {
      get length() { return storage.size; }, key: i => [...storage.keys()][i],
      getItem: k => storage.get(k), removeItem: k => storage.delete(k),
      setItem(k, v) {
        if (!writable) throw Error("저장 공간 부족");
        storage.set(k, v);
      },
    },
    async fetch(url, options) {
      calls.push({ url, body: options.body && JSON.parse(options.body) });
      const result = responses.shift();
      if (typeof result === "number") return { ok: false, status: result };
      return { ok: true, json: () => result };
    },
    AbortController, setTimeout, clearTimeout, crypto,
  });
  const settle = () => new Promise(resolve => setImmediate(resolve));
  await settle();
  return {
    calls, storage, root, notice, focused: () => focus,
    async click(text) {
      const buttons = [elements["#shelf"], ...root.walk(), ...notice.walk()].filter(n => n.tag === "button" && !n.hidden);
      const button = buttons.find(n => n.textContent === text || n.className === text);
      assert.ok(button, text);
      button.click();
      await settle();
    },
  };
}

test("숨긴 사건 조회에 실패해도 이어하기를 보존하고 복구 동작에 초점을 보낸다", async () => {
  const p = await player(saved, [[], 404, state(2)]);
  await p.click("이어하기 · v1");
  assert.equal(p.storage.get(slot), JSON.stringify(saved));
  assert.equal(p.focused(), p.notice);
  await p.click("다시 시도");
  assert.equal(p.root.querySelector("h1").textContent, "장면 2");
});

test("다른 탭에서 저장한 회차를 오래된 목록이나 늦게 도착한 시작 응답이 덮지 않는다", async () => {
  for (const pending of [false, true]) {
    const p = await player(null, [cases, { token: "fake2", state: { ...state(0), run_id: "second" } }]);
    const click = pending && p.click("조사 시작");
    p.storage.set(slot, JSON.stringify(saved));
    await (click || p.click("조사 시작"));
    assert.equal(p.storage.get(slot), JSON.stringify(saved));
    assert.equal(p.calls.length, pending ? 2 : 1);
    assert.equal(p.notice.hidden, false);
  }
});

test("선택 재전송은 요청 키를 유지하고 과거 영수증 대신 최신 장면을 표시한다", async () => {
  const p = await player(saved, [cases, state(0), 503, state(1), state(3)]);
  await p.click("이어하기 · v1");
  await p.click("choice");
  await p.click("다시 시도");
  assert.deepEqual(p.calls[2].body, p.calls[3].body);
  assert.equal(p.calls[4]?.url, "/api/v1/runs/first");
  assert.equal(p.root.querySelector("h1").textContent, "장면 3");
});

test("시작 응답이 유실된 뒤 원래 버튼을 눌러도 같은 회차를 요청한다", async () => {
  const p = await player(null, [cases, 503, { token: "fake", state: state(0) }]);
  await p.click("조사 시작");
  await p.click("조사 시작");
  assert.ok(p.calls[1].body.request_id);
  assert.deepEqual(p.calls[2].body, p.calls[1].body);
  assert.equal(p.root.querySelector("h1").textContent, "장면 0");
});

test("같은 선택 버튼으로 재시도하면 최신 상태를 조회하고 다음 장면에서는 새 키를 쓴다", async () => {
  const p = await player(saved, [cases, state(0), 503, state(1), state(3), state(4)]);
  await p.click("이어하기 · v1");
  await p.click("choice");
  await p.click("choice");
  assert.deepEqual(p.calls[3].body, p.calls[2].body);
  assert.equal(p.calls[4]?.url, "/api/v1/runs/first");
  assert.equal(p.root.querySelector("h1").textContent, "장면 3");
  await p.click("choice");
  assert.notEqual(p.calls[5].body.request_id, p.calls[2].body.request_id);
  assert.equal(p.calls[5].body.expected_seq, 3);
  assert.equal(p.calls.length, 6);
});

test("오래된 순번은 선택을 재전송하지 않고 최신 상태만 조회한다", async () => {
  const p = await player(saved, [cases, state(0), 409, state(2)]);
  await p.click("이어하기 · v1");
  await p.click("choice");
  assert.equal(p.calls.filter(c => c.body).length, 1);
  assert.equal(p.root.querySelector("h1").textContent, "장면 2");
});

test("시작 충돌은 같은 키로 복구하고 저장 공간이 부족하면 현재 탭에서 이어간다", async () => {
  const p = await player(null, [cases, 409, { token: "fake", state: state(0) }, cases, state(1)], { writable: false });
  await p.click("조사 시작");
  await p.click("다시 시도");
  assert.ok(p.calls[1].body.request_id);
  assert.deepEqual(p.calls[1].body, p.calls[2].body);
  assert.equal(p.storage.size, 0);
  assert.equal(p.notice.hidden, false);
  await p.click("사건 목록");
  await p.click("이어하기 · v1");
  assert.equal(p.root.querySelector("h1").textContent, "장면 1");
});

test("단서 조합이 틀리면 교체하고, 응답 유실 뒤 같은 조합은 같은 키로 다시 보낸다", async () => {
  const current = { ...state(2), investigation: { solved: [], challenges: [
    { id: "mission", title: "시각", question: "언제?", count: 2 },
  ] }, notes: ["a", "b", "c"].map(id => ({ id, title: id, fact: id })) };
  const won = { ...state(3), investigation: { solved: ["시각"], earned: "시각", challenges: [] } };
  const p = await player(saved, [cases, current, 400, 503, won, won]);
  await p.click("이어하기 · v1");
  const cards = [...p.root.walk()].filter(n => n.className === "evidence");
  cards[0].click();
  cards[1].click();
  await p.click("연결 확인");
  assert.match(p.focused().textContent, /맞물리지/);
  cards[1].click();
  cards[2].click();
  await p.click("연결 확인");
  await p.click("다시 시도");
  assert.equal(p.calls[3].url, "/api/v1/runs/first/proofs");
  assert.deepEqual(p.calls[3].body.note_ids, ["c", "a"]);
  assert.notEqual(p.calls[2].body.request_id, p.calls[3].body.request_id);
  assert.deepEqual(p.calls[3].body, p.calls[4].body);
  assert.ok([...p.root.walk()].some(n => n.className === "win"));
});
