import TodoSpec.Model

/-!
# 仕様の項目

`spec/requirements.md` の 1 文ずつを、振る舞い `f : Behavior` についての命題にする。
命題の名前の前の doc コメントに、元の文の ID を書く。

ここに書いた命題が「仕様を Lean で読むとこういう意味になる」という解釈そのもの。
解釈が原文とずれていないかは、人がレビューする (Lean は解釈の正しさまでは保証しない)。
-/

namespace TodoSpec.Items

open TodoSpec

/-- SPEC-001: タイトルを入力して追加すると、未完了の TODO が一覧の末尾に加わる -/
def addAppends (f : Behavior) : Prop :=
  ∀ s t, t ≠ .empty → (f.step s (.add t)).todos = s.todos ++ [⟨t, false⟩]

/-- SPEC-002: 空のタイトルでは追加できない -/
def addEmptyRejected (f : Behavior) : Prop :=
  ∀ s, (f.step s (.add .empty)).todos = s.todos

/-- SPEC-003: チェックを押すと、完了と未完了が切り替わる -/
def toggleFlips (f : Behavior) : Prop :=
  ∀ s i, (f.step s (.toggle i)).todos = setAt s.todos i (fun x => { x with done := !x.done })

/-- SPEC-004: 未完了の TODO は、タイトルを編集できる。
    「編集できる」を「空でない別のタイトルに変えられる」と読んだ。空のタイトルにしたときのことは
    どの文にも書かれていない (欠け: `TodoSpec.Findings.editToEmpty_gap`) -/
def editUndone (f : Behavior) : Prop :=
  ∀ s i x t, s.todos[i]? = some x → x.done = false → t ≠ .empty →
    (f.step s (.edit i t)).todos = setAt s.todos i (fun y => { y with title := t })

/-- SPEC-005: 完了した TODO のタイトルは編集できない (編集しても一覧は変わらない) -/
def doneNotEditable (f : Behavior) : Prop :=
  ∀ s i x t, s.todos[i]? = some x → x.done = true → (f.step s (.edit i t)).todos = s.todos

/-- SPEC-006: 削除した TODO は、直後であれば元に戻せる。
    「直後」がどこまでかは決まらない (曖昧さ: `TodoSpec.Findings.undoAfter_ambiguous`) ので、
    ここでは確実に「直後」と言える、削除のすぐ次の操作が元に戻すときだけを書いた -/
def undoRight (f : Behavior) : Prop :=
  ∀ s i x, s.todos[i]? = some x → x ∈ (f.run s [.delete i, .undo]).todos

/-- SPEC-007: 元に戻すと、削除した TODO が元の位置に戻る (一覧が削除の前と同じになる) -/
def undoSamePosition (f : Behavior) : Prop :=
  ∀ s i x, s.todos[i]? = some x → (f.run s [.delete i, .undo]).todos = s.todos

/-- SPEC-008: 画面上部の件数は、未完了の TODO の数を表示する -/
def countUndone (f : Behavior) : Prop :=
  ∀ s, f.count s = undoneCount s

/-- SPEC-009: 画面上部の件数は、一覧に表示している TODO の数と一致させる -/
def countShown (f : Behavior) : Prop :=
  ∀ s, f.count s = s.todos.length

/-- 実装が満たすべき項目すべて。
    SPEC-008 と SPEC-009 は両立しない (矛盾: `TodoSpec.Findings.count_contradiction`)。
    PO が決めるまで、仮に SPEC-008 を採って SPEC-009 を外している -/
def Spec (f : Behavior) : Prop :=
  addAppends f ∧ addEmptyRejected f ∧ toggleFlips f ∧ editUndone f ∧ doneNotEditable f ∧
    undoRight f ∧ undoSamePosition f ∧ countUndone f

end TodoSpec.Items
