// Quint が見つけた反例 (tests/fixtures/duplicate-trace.itf.json) を、実装 (src/sync.ts) で再生する。
//
// ITF は Quint / Apalache が出すトレースの形式で、各時点の状態が並ぶ。
// 隣り合う状態の差から、どの action が起きたかを求め、同じ操作を実装に起こす。
import { describe, expect, it } from "vitest";
import trace from "./fixtures/duplicate-trace.itf.json";
import { SyncSimulation } from "../src/sync";

type Big = { "#bigint": string };
type ItfState = {
  added: { "#set": Big[] };
  inflight: { "#set": { add: Big; attempt: Big }[] };
  acked: { "#set": Big[] };
  server: Big[];
};

const n = (b: Big) => Number(b["#bigint"]);
const reqs = (s: ItfState) => s.inflight["#set"].map((r) => ({ add: n(r.add), attempt: n(r.attempt) }));

type Action =
  | { type: "userAdd" }
  | { type: "retry"; add: number }
  | { type: "deliver"; add: number; attempt: number }
  | { type: "lose"; add: number; attempt: number };

/** 隣り合う 2 つの状態の差から、起きた action を求める */
function actionBetween(prev: ItfState, next: ItfState): Action {
  if (next.added["#set"].length > prev.added["#set"].length) return { type: "userAdd" };
  const before = reqs(prev);
  const after = reqs(next);
  const added = after.find((r) => !before.some((p) => p.add === r.add && p.attempt === r.attempt));
  if (added) return { type: "retry", add: added.add };
  const removed = before.find((p) => !after.some((r) => r.add === p.add && r.attempt === p.attempt))!;
  const delivered = next.server.length > prev.server.length || next.acked["#set"].length > prev.acked["#set"].length;
  return { type: delivered ? "deliver" : "lose", ...removed };
}

function replay(useKey: boolean): SyncSimulation {
  const sim = new SyncSimulation(useKey);
  const states = trace.states as unknown as ItfState[];
  for (let i = 1; i < states.length; i++) {
    const a = actionBetween(states[i - 1], states[i]);
    const at = (r: { add: number; attempt: number }) =>
      sim.inflight.findIndex((x) => x.add === r.add && x.attempt === r.attempt);
    switch (a.type) {
      case "userAdd": sim.userAdd(`todo ${sim.added.length}`); break;
      case "retry": sim.retry(a.add); break;
      case "deliver": sim.deliver(at(a)); break;
      case "lose": sim.lose(at(a)); break;
    }
  }
  return sim;
}

describe("Quint の反例の再生 (SPEC-010)", () => {
  it("単純な設計では、Quint の反例どおりに TODO が二重にできる", () => {
    const sim = replay(false);
    expect(sim.hasDuplicate()).toBe(true);
    // 実装の最終状態が、Quint のモデルの最終状態と一致する
    const last = trace.states.at(-1) as unknown as ItfState;
    expect(sim.server.map((t) => t.add)).toEqual(last.server.map(n));
  });

  it("冪等キーの設計では、同じ操作の列でも二重にならない", () => {
    expect(replay(true).hasDuplicate()).toBe(false);
  });
});
