import { randomUUID } from "expo-crypto";
import { useEffect, useRef, useState } from "react";
import { api, ApiError, origin, type Case, type Proof, type Session, type State } from "./api";
import { readSession, remember } from "./session";

function describe(error: unknown) {
  if (!(error instanceof ApiError)) {
    return `연결이 끊어졌어요. FastAPI 주소와 네트워크를 확인하고 같은 버튼을 다시 눌러 주세요.\n${origin}`;
  }
  switch (error.status) {
    case 400: return "아직 맞물리지 않아요. 선택한 단서를 눌러 빼고 다른 관찰과 연결해 보세요.";
    case 401: case 403: case 404: return "이 회차나 사건을 찾을 수 없어요. 사건 목록을 갱신하고 새로 시작해 주세요.";
    case 409: return "목록 또는 진행 상태가 바뀌었어요. 새로고침해 주세요.";
    default: return `서버에서 요청을 처리하지 못했어요 (HTTP ${error.status}). 같은 버튼을 다시 눌러 주세요.`;
  }
}

export function useGame() {
  const [cases, setCases] = useState<Case[]>([]);
  const [session, setSession] = useState<Session | null>(null);
  const [state, setState] = useState<State | null>(null);
  const [notice, setNotice] = useState("");
  const [volatile, setVolatile] = useState(false);
  const [busy, setBusy] = useState(true);
  const active = useRef(false);
  const pending = useRef<{ key: string; id: string } | null>(null);

  // Synchronous guard against double taps. An ambiguous timeout keeps the request id.
  async function run(work: () => Promise<void>, scope: "catalog" | "run" = "catalog") {
    if (active.current) return;
    active.current = true;
    setBusy(true);
    setNotice("");
    try {
      await work();
    } catch (error) {
      if (scope === "run" && error instanceof ApiError && [401, 403, 404].includes(error.status)) {
        // 개발 서버의 DB가 일시적으로 바뀌었을 수 있어 이어하기 정보는 보존한다.
        setState(null);
        setNotice("현재 서버에서 이 회차를 열 수 없어요. 저장 정보는 유지했어요. 서버와 DB를 확인한 뒤 다시 이어 주세요.");
      } else {
        setNotice(describe(error));
      }
    } finally {
      active.current = false;
      setBusy(false);
    }
  }

  function requestId(key: string) {
    if (pending.current?.key !== key) pending.current = { key, id: randomUUID() };
    return pending.current.id;
  }

  function catalog(boot = false) {
    void run(async () => {
      setState(null);
      if (boot) {
        try {
          setSession(await readSession());
        } catch {
          setVolatile(true);
        }
      }
      setCases(await api.list());
    });
  }

  useEffect(() => { catalog(true); }, []);

  function start(item: Case) {
    void run(async () => {
      const key = JSON.stringify(["start", item.case_id, item.version]);
      const response = await api.start(item.case_id, requestId(key));
      const next = { origin, run_id: response.state.run_id, token: response.token };
      pending.current = null;
      setSession(next);
      setState(response.state);
      try {
        await remember(next);
        setVolatile(false);
      } catch {
        setVolatile(true);
      }
    });
  }

  function resume() {
    if (!session) return;
    void run(async () => setState(await api.load(session)), "run");
  }

  function choose(choice: string | Proof) {
    if (!session || !state) return;
    void run(async () => {
      const key = JSON.stringify(["choose", session.run_id, state.seq, choice]);
      const retry = pending.current?.key === key;
      const result = await api.advance(session, choice, state.seq, requestId(key), retry);
      setState(result.state);
      if (result.changed) setNotice("진행 기록이 바뀌어 최신 장면을 불러왔어요. 선택지를 다시 확인해 주세요.");
      pending.current = null;
    }, "run");
  }

  return { cases, session, state, busy, notice, volatile, catalog, start, resume, choose };
}
