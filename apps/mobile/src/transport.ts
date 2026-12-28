// Player projections only. Never import Studio data, release snapshots, or grading rules.
export type Case = { case_id: string; title: string; description: string; version: number };
export type Proof = { mission_id: string; note_ids: string[] };
export type Challenge = { id: string; title: string; question: string; count: number };
export type State = Omit<Case, "description"> & {
  run_id: string;
  seq: number;
  investigation: { challenges: Challenge[]; solved: string[]; earned: string; new_notes: number } | null;
  scene: { id: string; title: string; body: string; kind: "normal" | "ending" };
  choices: { id: string; label: string }[];
  posts: { id: string; name: string; handle: string; time: string; body: string; parent: string }[];
  dms: { id: string; name: string; question: string; reply: string }[];
  missions: { id: string; title: string; question: string; hints: string[] }[];
  notes: { id: string; title: string; fact: string; limit: string }[];
};

export type Session = { origin: string; run_id: string; token: string };
export class ApiError extends Error {
  readonly status: number;
  constructor(status: number) {
    super(`HTTP ${status}`);
    this.status = status;
  }
}

export function createApi(origin: string) {
  async function request<T>(path: string, token?: string, body?: object): Promise<T> {
    const controller = new AbortController();
    const timer = setTimeout(() => controller.abort(), 15000);
    try {
      const response = await fetch(`${origin}/api/v1${path}`, {
        signal: controller.signal,
        method: body ? "POST" : "GET",
        headers: {
          Accept: "application/json",
          ...(token && { Authorization: `Bearer ${token}` }),
          ...(body && { "Content-Type": "application/json" }),
        },
        body: body && JSON.stringify(body),
      });
      if (!response.ok) throw new ApiError(response.status);
      return await response.json() as T;
    } finally {
      clearTimeout(timer);
    }
  }

  const runPath = (session: Session) => {
    if (session.origin !== origin) throw new Error("Session origin changed");
    return "/runs/" + encodeURIComponent(session.run_id);
  };
  const load = (s: Session) => request<State>(runPath(s), s.token);
  const choose = (s: Session, choice_id: string, expected_seq: number, request_id: string) =>
    request<State>(runPath(s) + "/choices", s.token, { choice_id, expected_seq, request_id });

  // 재전송 영수증은 최초 선택 직후의 장면이다. 다른 화면에서 이미 더 진행했을 수 있다.
  async function advance(s: Session, choice: string | Proof, seq: number, id: string, retry: boolean) {
    let receipt: State;
    try {
      receipt = typeof choice === "string" ? await choose(s, choice, seq, id)
        : await request<State>(runPath(s) + "/proofs", s.token, { ...choice, expected_seq: seq, request_id: id });
    } catch (error) {
      if (!(error instanceof ApiError) || error.status !== 409) throw error;
      return { state: await load(s), changed: true };
    }
    if (!retry) return { state: receipt, changed: false };
    const state = await load(s);
    return { state, changed: state.seq !== receipt.seq };
  }

  return {
    list: () => request<Case[]>("/cases"),
    start: (case_id: string, request_id: string) =>
      request<{ token: string; state: State }>("/runs", undefined, { case_id, request_id }),
    load, choose, advance,
  };
}
