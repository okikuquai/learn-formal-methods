// Lean (spec/lean/Vectors.lean) が生成したケースで、src/todo.ts が仕様どおりかを確かめる。
// 期待値は Lean の参照実装が計算したもので、ここでは 1 つも手で書いていない。
import { describe, expect, it } from "vitest";
import cases from "./cases.json";
import { count, initialState, run, type Event } from "../src/todo";

type Case = {
  id: string;
  events: Event[];
  expected?: { todos: { title: string; done: boolean }[]; count: number };
  skip?: string[];
};

const all = cases.cases as Case[];
const decided = all.filter((c) => c.expected);
const undecided = all.filter((c) => c.skip);

describe(`Lean が生成したケース (${decided.length} 件、仕様が未決定で skip ${undecided.length} 件)`, () => {
  it.each(decided.map((c) => [c.id, c] as const))("%s", (_, c) => {
    const s = run(initialState, c.events);
    expect({ todos: s.todos, count: count(s) }).toEqual(c.expected);
  });

  it.skip.each(undecided.map((c) => [c.id, c.skip!.join(" / ")] as const))("%s: %s", () => {});
});
