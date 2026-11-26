// TODO の画面の振る舞い (spec/lean の仕様を実装したもの)。
//
// 仕様の項目ごとに、どこで実現しているかを SPEC-xxx で示す。
// この実装が仕様どおりかは、Lean が生成したテストケース (tests/cases.json) で確かめる。

export type Todo = { title: string; done: boolean };

export type State = {
  todos: Todo[];
  /** 元に戻せる直前の削除 (位置と TODO)。なければ null */
  trash: { index: number; todo: Todo } | null;
};

export type Event =
  | { type: "add"; title: string }
  | { type: "toggle"; index: number }
  | { type: "edit"; index: number; title: string }
  | { type: "delete"; index: number }
  | { type: "undo" };

export const initialState: State = { todos: [], trash: null };

const isEmptyTitle = (title: string) => title.trim() === "";

/**
 * 仕様が決めていないところの、この実装での仮の選択。
 * 仕様が決まるまで、ここに当たるテストケースは skip になる (tests/cases.json の "skip")。
 *
 * - SPEC-006 の「直後」: 削除の次の操作まで (Lean の UndoReading.nextOperation)
 * - 編集で空のタイトルにしたとき: 受け付けない (Lean の EmptyEditFilling.reject)
 */
export const provisional = { undo: "nextOperation", emptyEdit: "reject" } as const;

export function step(s: State, e: Event): State {
  switch (e.type) {
    case "add":
      // SPEC-002: 空のタイトルでは追加できない
      if (isEmptyTitle(e.title)) return s;
      // SPEC-001: 未完了の TODO が末尾に加わる
      return { todos: [...s.todos, { title: e.title, done: false }], trash: null };

    case "toggle":
      // SPEC-003: 完了と未完了が切り替わる
      return {
        todos: s.todos.map((t, i) => (i === e.index ? { ...t, done: !t.done } : t)),
        trash: null,
      };

    case "edit": {
      const target = s.todos[e.index];
      if (!target) return s;
      // SPEC-005: 完了した TODO は編集できない
      if (target.done) return s;
      // 仕様に無い (欠け)。仮に受け付けない
      if (isEmptyTitle(e.title)) return s;
      // SPEC-004: 未完了の TODO は編集できる
      return {
        todos: s.todos.map((t, i) => (i === e.index ? { ...t, title: e.title } : t)),
        trash: null,
      };
    }

    case "delete": {
      const target = s.todos[e.index];
      if (!target) return s;
      return {
        todos: s.todos.filter((_, i) => i !== e.index),
        trash: { index: e.index, todo: target },
      };
    }

    case "undo": {
      // SPEC-006: 直後なら元に戻せる (「直後」は仮に、削除の次の操作まで)
      if (!s.trash) return s;
      // SPEC-007: 元の位置に戻る
      const todos = [...s.todos];
      todos.splice(s.trash.index, 0, s.trash.todo);
      return { todos, trash: null };
    }
  }
}

/**
 * SPEC-008: 画面上部の件数は、未完了の TODO の数。
 * SPEC-009 (一覧に表示している数) とは両立しない (矛盾)。仮に SPEC-008 を採っている
 */
export function count(s: State): number {
  return s.todos.filter((t) => !t.done).length;
}

export function run(s: State, events: Event[]): State {
  return events.reduce(step, s);
}
