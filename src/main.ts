import { count, initialState, step, type Event, type State } from "./todo";
import { SyncSimulation } from "./sync";

const $ = <T extends HTMLElement>(id: string) => document.getElementById(id) as T;

// ---- 仕様 (Lean) の TODO 画面 ----

let state: State = initialState;

/** 操作に当たる仕様の項目と、その操作で何が起きたかの説明 */
function describe(before: State, e: Event, after: State): string {
  const unchanged = JSON.stringify(before.todos) === JSON.stringify(after.todos);
  switch (e.type) {
    case "add":
      return unchanged
        ? "SPEC-002: 空のタイトルでは追加できない"
        : "SPEC-001: 未完了の TODO が末尾に加わる";
    case "toggle":
      return "SPEC-003: 完了と未完了が切り替わる";
    case "edit":
      if (before.todos[e.index]?.done) return "SPEC-005: 完了した TODO は編集できない";
      if (e.title.trim() === "") return "仕様に無い（欠け）: 空にする編集は、仮に受け付けない";
      return "SPEC-004: 未完了の TODO は編集できる";
    case "delete":
      return "削除。SPEC-006: 直後なら元に戻せる";
    case "undo":
      return before.trash
        ? "SPEC-007: 削除した TODO が元の位置に戻る"
        : "SPEC-006 の「直後」を過ぎたので戻せない（「直後」は仮に、削除の次の操作まで）";
  }
}

function dispatch(e: Event) {
  const before = state;
  state = step(state, e);
  const li = document.createElement("li");
  li.textContent = describe(before, e, state);
  $("log").prepend(li);
  render();
}

function render() {
  $("count").textContent = String(count(state)); // SPEC-008
  const list = $("todos");
  list.replaceChildren(
    ...state.todos.map((t, index) => {
      const li = document.createElement("li");
      li.className = t.done ? "done" : "";
      const check = document.createElement("input");
      check.type = "checkbox";
      check.checked = t.done;
      check.onchange = () => dispatch({ type: "toggle", index });
      const title = document.createElement("span");
      title.textContent = t.title;
      const edit = document.createElement("button");
      edit.textContent = "編集";
      edit.onclick = () => {
        // その場で入力欄に切り替える。空のまま保存すると、仕様に無い「空への編集」を試せる
        const field = document.createElement("input");
        field.value = t.title;
        const save = document.createElement("button");
        save.textContent = "保存";
        save.onclick = () => dispatch({ type: "edit", index, title: field.value });
        title.replaceWith(field);
        edit.replaceWith(save);
        field.focus();
      };
      const del = document.createElement("button");
      del.textContent = "削除";
      del.onclick = () => dispatch({ type: "delete", index });
      li.append(check, title, edit, del);
      return li;
    }),
  );
  ($("undo") as HTMLButtonElement).disabled = false;
}

$("add-form").onsubmit = (ev) => {
  ev.preventDefault();
  const input = $<HTMLInputElement>("title");
  dispatch({ type: "add", title: input.value });
  input.value = "";
};
$("undo").onclick = () => dispatch({ type: "undo" });

// ---- 設計 (Quint) の同期のシミュレーション ----

let sim = new SyncSimulation(false);

function renderSync() {
  $("sync-added").replaceChildren(
    ...sim.added.map((title, add) => {
      const li = document.createElement("li");
      const acked = sim.acked.has(add);
      li.textContent = `${title}（送信 ${sim.sends.get(add)} 回${acked ? "・成功" : "・応答待ち"}）`;
      if (!acked) {
        const retry = document.createElement("button");
        retry.textContent = "時間切れ・再送";
        retry.onclick = () => { sim.retry(add); renderSync(); };
        li.append(retry);
      }
      return li;
    }),
  );
  $("inflight").replaceChildren(
    ...sim.inflight.map((r, i) => {
      const li = document.createElement("li");
      li.textContent = `「${r.title}」${r.attempt + 1} 回目の送信${r.key ? `（キー ${r.key}）` : ""}`;
      const deliver = document.createElement("button");
      deliver.textContent = "届く";
      deliver.onclick = () => { sim.deliver(i); renderSync(); };
      const lose = document.createElement("button");
      lose.textContent = "失われる";
      lose.onclick = () => { sim.lose(i); renderSync(); };
      li.append(deliver, lose);
      return li;
    }),
  );
  $("server").replaceChildren(
    ...sim.server.map((t) => {
      const li = document.createElement("li");
      li.textContent = t.title;
      return li;
    }),
  );
  $("dup").hidden = !sim.hasDuplicate();
}

function resetSync() {
  sim = new SyncSimulation($<HTMLInputElement>("use-key").checked);
  renderSync();
}

$("sync-form").onsubmit = (ev) => {
  ev.preventDefault();
  const input = $<HTMLInputElement>("sync-title");
  if (input.value.trim() === "") return;
  sim.userAdd(input.value);
  input.value = "";
  renderSync();
};
$("use-key").onchange = resetSync;
$("sync-reset").onclick = resetSync;

render();
renderSync();
