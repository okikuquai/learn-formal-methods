import TodoSpec.Items

/-!
# 仕様どおりの振る舞い (参照実装)

項目を満たす振る舞いを 1 つ具体的に書き、本当に満たすことを証明する。
項目どうしが矛盾していれば、こういう振る舞いは書けない (証明が通らない)。

仕様の文から決まらないところは、どちらかに決めずに引数 (`Reading`、`Filling`) にしておく。
どの値を選んでも項目を満たす (`reference_satisfies`) が、結果は値によって変わる
(`TodoSpec.Findings`)。それが PO に決めてもらうべきこと。
-/

namespace TodoSpec

/-- SPEC-006 の「直後」の読み方 -/
inductive UndoReading where
  /-- 削除の次の操作まで。ほかの操作をすると、元に戻せなくなる -/
  | nextOperation
  /-- 次に別の TODO を削除するまで -/
  | untilNextDelete
  deriving DecidableEq, Repr

/-- 未完了の TODO を空のタイトルに編集したとき (どの文にも書かれていない) の埋め方 -/
inductive EmptyEditFilling where
  /-- 編集を受け付けない (タイトルは変わらない) -/
  | reject
  /-- 空のタイトルのまま残す -/
  | keepEmpty
  deriving DecidableEq, Repr

structure Choice where
  undo : UndoReading
  emptyEdit : EmptyEditFilling
  deriving DecidableEq, Repr

/-- 削除以外の操作をしたあとの、元に戻せる削除 -/
def keepTrash (c : Choice) (tr : Option (Nat × Todo)) : Option (Nat × Todo) :=
  match c.undo with
  | .nextOperation => none
  | .untilNextDelete => tr

def refStep (c : Choice) (s : State) : Event → State
  | .add t => if t = .empty then s else ⟨s.todos ++ [⟨t, false⟩], keepTrash c s.trash⟩
  | .toggle i => ⟨setAt s.todos i (fun x => { x with done := !x.done }), keepTrash c s.trash⟩
  | .edit i t =>
    match s.todos[i]? with
    | none => s
    | some x =>
      if x.done then s
      else if t = .empty then
        match c.emptyEdit with
        | .reject => s
        | .keepEmpty => ⟨setAt s.todos i (fun y => { y with title := .empty }), keepTrash c s.trash⟩
      else ⟨setAt s.todos i (fun y => { y with title := t }), keepTrash c s.trash⟩
  | .delete i =>
    match s.todos[i]? with
    | none => s
    | some x => ⟨removeAt s.todos i, some (i, x)⟩
  | .undo =>
    match s.trash with
    | none => s
    | some (i, x) => ⟨insertAt s.todos i x, none⟩

def reference (c : Choice) : Behavior where
  step := refStep c
  count := undoneCount

open Items in
/-- どの読み方・埋め方を選んでも、参照実装は仕様の項目をすべて満たす -/
theorem reference_satisfies (c : Choice) : Spec (reference c) := by
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · intro s t ht; simp [reference, refStep, ht]
  · intro s; simp [reference, refStep]
  · intro s i; simp [reference, refStep]
  · intro s i x t hx hd ht; simp [reference, refStep, hx, hd, ht]
  · intro s i x t hx hd; simp [reference, refStep, hx, hd]
  · intro s i x hx
    simp [Behavior.run, reference, refStep, hx, insertAt_removeAt s.todos i x hx]
    exact List.mem_of_getElem? hx
  · intro s i x hx
    simp [Behavior.run, reference, refStep, hx, insertAt_removeAt s.todos i x hx]
  · intro s; rfl

end TodoSpec
