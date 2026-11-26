/-!
# TODO アプリのモデル

仕様書 (`spec/requirements.md`) の言葉を型にする。ここでは「何をすべきか」(仕様) だけを扱い、
通信や保存のような「どう作るか」(設計) は扱わない。設計は `spec/quint/` に書く。
-/

namespace TodoSpec

/-- タイトル。実際の文字列そのものではなく、仕様にとって意味のある違いだけを残す (抽象化)。
    テストでは `a` → "a"、`b` → "b"、`empty` → "" に対応させる -/
inductive Title where
  | a
  | b
  /-- 空 (空白だけを含む) -/
  | empty
  deriving DecidableEq, Repr

structure Todo where
  title : Title
  done : Bool
  deriving DecidableEq, Repr

/-- 画面の状態: 一覧と、元に戻せる直前の削除 (位置と TODO) -/
structure State where
  todos : List Todo
  trash : Option (Nat × Todo)
  deriving DecidableEq, Repr

def State.empty : State := ⟨[], none⟩

/-- 利用者の操作。TODO は一覧の位置 (0 始まり) で指す -/
inductive Event where
  | add (t : Title)
  | toggle (i : Nat)
  | edit (i : Nat) (t : Title)
  | delete (i : Nat)
  | undo
  deriving DecidableEq, Repr

/-- アプリの振る舞い: 操作でどう状態が変わり、画面上部の件数に何を出すか。
    仕様の項目は、この型の値についての命題として書く (`TodoSpec.Items`) -/
structure Behavior where
  step : State → Event → State
  count : State → Nat

/-- 操作を順に起こす -/
def Behavior.run (f : Behavior) (s : State) (es : List Event) : State :=
  es.foldl f.step s

/-! ## リストの操作 (標準ライブラリに頼らず、証明しやすい形で自前で書く) -/

def setAt {α : Type} : List α → Nat → (α → α) → List α
  | [], _, _ => []
  | x :: xs, 0, g => g x :: xs
  | x :: xs, n + 1, g => x :: setAt xs n g

def removeAt {α : Type} : List α → Nat → List α
  | [], _ => []
  | _ :: xs, 0 => xs
  | x :: xs, n + 1 => x :: removeAt xs n

def insertAt {α : Type} : List α → Nat → α → List α
  | xs, 0, a => a :: xs
  | [], _ + 1, a => [a]
  | x :: xs, n + 1, a => x :: insertAt xs n a

/-- 位置 `i` から取り除いたものを、同じ位置に戻すと元に戻る -/
theorem insertAt_removeAt {α : Type} :
    ∀ (xs : List α) (i : Nat) (x : α), xs[i]? = some x → insertAt (removeAt xs i) i x = xs
  | [], _, _, h => by simp at h
  | y :: ys, 0, x, h => by simp at h; simp [removeAt, insertAt, h]
  | y :: ys, n + 1, x, h => by
    simp at h
    simp [removeAt, insertAt, insertAt_removeAt ys n x h]

def undoneCount (s : State) : Nat := (s.todos.filter (!·.done)).length

end TodoSpec
