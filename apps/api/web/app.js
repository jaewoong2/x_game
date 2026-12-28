"use strict";

// Only render the public state. No branch targets or answers ship in this client.
const screenRoot = document.querySelector("#screen");
const shelf = document.querySelector("#shelf");
const notice = document.querySelector("#notice");
const activity = document.querySelector("#activity");
let saves = new Map();
let busy = false;
let persistent = true;
let noteOpen = window.matchMedia("(min-width: 800px)").matches;
const key = id => "deadfeed.preview.v1." + id;

function readSaves() {
  if (!persistent) return;
  const current = new Map();
  try {
    for (let i = 0; i < localStorage.length; i++) {
      const k = localStorage.key(i);
      if (!k || !k.startsWith(key(""))) continue;
      const raw = localStorage.getItem(k);
      try {
        const v = JSON.parse(raw);
        if (v && typeof v.token === "string" && typeof v.run_id === "string" &&
            typeof v.title === "string" && Number.isInteger(v.version)) {
          current.set(k.slice(key("").length), v);
        }
      } catch { /* Ignore a broken entry without blocking other cases. */ }
    }
    saves = current;
  } catch { persistent = false; }
}
function unchanged(caseId, expected) {
  readSaves();
  if (saves.get(caseId)?.run_id === expected?.run_id) return true;
  warn("다른 탭에서 이어하기가 바뀌었습니다. 목록을 다시 확인해 주세요.", catalog, "목록 새로 고침");
  return false;
}
function save(caseId, value) {
  saves.set(caseId, value);
  if (!persistent) return;
  try { localStorage.setItem(key(caseId), JSON.stringify(value)); }
  catch { persistent = false; }
}

// All player-visible strings, including titles and labels, are untrusted text.
function el(tag, style, value) {
  const node = document.createElement(tag);
  if (style) node.className = style;
  if (value != null) node.textContent = value;
  return node;
}
function button(text, style, onClick) {
  const b = el("button", style, text);
  b.type = "button";
  b.addEventListener("click", onClick);
  return b;
}
function uuid() {
  if (crypto.randomUUID) return crypto.randomUUID();
  const bytes = crypto.getRandomValues(new Uint8Array(16));
  bytes[6] = (bytes[6] & 15) | 64;
  bytes[8] = (bytes[8] & 63) | 128;
  return Array.from(bytes, (n, i) =>
    ([4, 6, 8, 10].includes(i) ? "-" : "") + n.toString(16).padStart(2, "0")).join("");
}
async function api(path, token, body) {
  const headers = { Accept: "application/json" };
  if (token) headers.Authorization = "Bearer " + token;
  if (body) headers["Content-Type"] = "application/json";
  const ctrl = new AbortController();
  const timeout = setTimeout(() => ctrl.abort(), 12000);
  try {
    const r = await fetch("/api/v1/" + path, {
      method: body ? "POST" : "GET", headers, cache: "no-store",
      body: body ? JSON.stringify(body) : undefined, signal: ctrl.signal,
    });
    if (!r.ok) throw Object.assign(new Error("HTTP"), { status: r.status });
    return await r.json();
  } finally { clearTimeout(timeout); }
}
function warn(message, action, label) {
  notice.replaceChildren(el("span", "", message));
  if (action) notice.append(button(label, "quiet", action));
  notice.hidden = false;
  if (action) notice.focus({ preventScroll: true });
  notice.scrollIntoView({ block: "nearest" });
}
async function perform(work, retried = false) {
  if (busy) return;
  busy = true;
  notice.hidden = true;
  notice.replaceChildren();
  activity.textContent = "불러오는 중…";
  screenRoot.setAttribute("aria-busy", "true");
  const pending = document.querySelectorAll("button:enabled");
  pending.forEach(b => { b.disabled = true; });
  try {
    await work(retried);
    if (!persistent && notice.hidden) warn("저장 공간을 사용할 수 없어 이 탭에서만 이어할 수 있습니다.");
  } catch (e) {
    // 서버나 DB를 잠시 바꿔도 이 브라우저의 이어하기는 보존한다.
    const retry = () => perform(work, true);
    if ([401, 403, 404].includes(e.status)) {
      warn("불러올 수 없습니다. 기존 이어하기는 유지됩니다. 서버와 사건 목록을 확인해 주세요.", retry, "다시 시도");
    } else if (e.status === 409) {
      warn("시작 요청이 충돌했습니다. 같은 요청으로 다시 시도해 주세요.", retry, "다시 시도");
    } else if (e.status && e.status < 500) {
      warn("요청을 처리할 수 없습니다. 목록을 새로 고친 뒤 다시 시도해 주세요.", catalog, "목록 새로 고침");
    } else {
      // The same closure reuses the original request_id on uncertain writes.
      warn("서버 응답을 받지 못했습니다. FastAPI 실행 상태를 확인해 주세요.", retry, "다시 시도");
    }
  } finally {
    busy = false;
    screenRoot.removeAttribute("aria-busy");
    pending.forEach(b => { b.disabled = false; });
    activity.textContent = "";
  }
}
// 같은 화면의 원래 버튼과 오류 안내의 재시도 버튼은 하나의 요청을 공유한다.
function writeAction(work) {
  let requestId;
  return () => {
    const retried = requestId !== undefined;
    requestId ??= uuid();
    return perform(retry => work(requestId, retry), retried);
  };
}
function show(title, playing, ...contents) {
  document.title = title + " · DEADFEED";
  shelf.hidden = !playing;
  screenRoot.replaceChildren(...contents);
  window.scrollTo(0, 0);
  const heading = screenRoot.querySelector("h1");
  heading.tabIndex = -1;
  heading.focus({ preventScroll: true });
}
function catalog() {
  perform(async () => {
    const cases = await api("cases");
    readSaves();
    const header = el("div", "section-title");
    header.append(el("h1", "", "사건 보관함"), el("span", "count", cases.length + "건"));
    const list = el("div", "library");
    const active = new Set(cases.map(c => c.case_id));
    for (const [index, c] of cases.entries()) {
      const card = el("article", "case" + (index ? "" : " cover"));
      if (!index) card.append(document.querySelector("#art").content.cloneNode(true));
      const info = el("div", "info");
      const meta = el("div", "eyebrow", "CASE " + String(index + 1).padStart(2, "0"));
      meta.append(el("span", "version", "v" + c.version));
      const actions = el("div", "actions");
      const saved = saves.get(c.case_id);
      const begin = startAction(c.case_id, saved);
      if (saved) actions.append(button("이어하기 · v" + saved.version, "primary", () => resume(c.case_id, saved)));
      actions.append(button(saved ? "새 회차" : "조사 시작", saved ? "quiet" : "primary", () => {
        if (saved && !window.confirm("새 회차로 시작하면 이 브라우저의 이어하기가 새 회차로 바뀝니다.")) return;
        begin();
      }));
      info.append(meta, el("h2", "", c.title), el("p", "copy", c.description), actions);
      card.append(info);
      list.append(card);
    }
    if (!cases.length) list.append(el("p", "panel", "현재 새로 시작할 수 있는 사건이 없습니다."));
    for (const [id, saved] of saves) {
      if (active.has(id)) continue;
      const row = el("article", "old-run panel");
      row.append(el("h2", "", saved.title), button("이어하기 · v" + saved.version, "quiet", () => resume(id, saved)));
      list.append(row);
    }
    show("사건 보관함", false, header, list);
  });
}
function startAction(caseId, previous) {
  return writeAction(async requestId => {
    if (!unchanged(caseId, previous)) return;
    const { token, state } = await api("runs", null, { case_id: caseId, request_id: requestId });
    if (!unchanged(caseId, previous)) return;
    const saved = { token, run_id: state.run_id, title: state.title, version: state.version };
    render(state, saved);
    save(caseId, saved);
  });
}
const runPath = saved => "runs/" + encodeURIComponent(saved.run_id);
function resume(caseId, saved) {
  perform(async () => {
    if (unchanged(caseId, saved)) render(await api(runPath(saved), saved.token), saved);
  });
}
function choiceAction(state, saved, id) {
  return writeAction(async (requestId, retried) => {
    const body = { choice_id: id, request_id: requestId, expected_seq: state.seq };
    let next;
    try {
      next = await api(runPath(saved) + "/choices", saved.token, body);
    } catch (e) {
      if (e.status !== 409) throw e;
    }
    // 재전송 영수증은 선택 직후 장면이므로 다른 탭이 진행한 최신 장면과 다를 수 있다.
    const current = !next || retried ? await api(runPath(saved), saved.token) : next;
    render(current, saved);
    if (current.seq !== next?.seq) warn("다른 곳에서 진행한 기록을 불러왔습니다. 현재 장면을 확인해 주세요.");
  });
}
function posts(items) {
  const section = el("section", "panel feed");
  section.append(el("h2", "subhead", "공개 피드"));
  const names = new Map(items.map(p => [p.id, p.name]));
  for (const p of items) {
    const post = el("article", "post" + (p.parent ? " reply" : ""));
    const head = el("div", "byline");
    head.append(el("strong", "", p.name), el("span", "", p.handle), el("span", "time", p.time));
    const text = el("div", "message");
    text.append(head);
    if (p.parent) {
      text.append(el("span", "reply-to", names.has(p.parent) ? names.get(p.parent) + " 님에게 보낸 답글" : "답글"));
    }
    text.append(el("p", "copy", p.body));
    const avatar = el("span", "avatar", Array.from(p.name)[0] || "·");
    avatar.setAttribute("aria-hidden", "true");
    post.append(avatar, text);
    section.append(post);
  }
  return section;
}
function conversation(dm) {
  const box = el("section", "panel messages");
  box.append(el("h2", "subhead", "비공개 DM · " + dm.name),
    el("p", "copy question", dm.question), el("p", "copy response", dm.reply));
  return box;
}
function mission(item) {
  const box = el("section", "panel mission");
  box.append(el("span", "eyebrow", "MISSION"), el("h2", "", item.title), el("p", "copy", item.question));
  item.hints.forEach((text, i) => {
    const help = el("details", "hint");
    help.append(el("summary", "", "힌트 " + (i + 1)), el("p", "copy", text));
    box.append(help);
  });
  return box;
}
function notebook(notes) {
  const box = el("details", "panel notebook");
  box.open = noteOpen;
  box.addEventListener("toggle", () => { if (box.isConnected) noteOpen = box.open; });
  const title = el("summary", "", "단서 노트");
  title.append(el("span", "count", String(notes.length)));
  box.append(title);
  if (!notes.length) box.append(el("p", "empty", "조사 중 확인한 단서가 여기에 남습니다."));
  for (const n of [...notes].reverse()) {
    const card = el("details", "note");
    card.append(el("summary", "", n.title), el("p", "copy", n.fact));
    if (n.limit) card.append(el("p", "copy limit", n.limit));
    box.append(card);
  }
  return box;
}
function render(state, saved) {
  const { scene, choices, notes } = state;
  const end = scene.kind === "ending";
  const header = el("div", "section-title run-title");
  header.append(el("span", "", state.title + " · v" + state.version),
    el("span", "eyebrow", end ? "ENDING" : "STEP " + String(state.seq + 1).padStart(2, "0")));
  const grid = el("div", "play");
  const main = el("div", "story");
  const intro = el("section", "intro" + (end ? " ending" : ""));
  intro.append(el("h1", "", scene.title), el("p", "copy", scene.body));
  main.append(intro);
  if (state.posts.length) main.append(posts(state.posts));
  for (const dm of state.dms) main.append(conversation(dm));
  for (const item of state.missions) main.append(mission(item));
  const actions = el("section", "decide");
  actions.append(el("h2", "subhead", end ? "조사 종료" : "다음 행동"));
  choices.forEach((c, i) => {
    const b = button("", "choice", choiceAction(state, saved, c.id));
    b.append(el("span", "number", String(i + 1).padStart(2, "0")), el("span", "", c.label));
    actions.append(b);
  });
  if (end || !choices.length) actions.append(button("사건 목록으로", "quiet", catalog));
  main.append(actions);
  grid.append(main, notebook(notes));
  show(scene.title, true, header, grid);
}
shelf.addEventListener("click", catalog);
catalog();
