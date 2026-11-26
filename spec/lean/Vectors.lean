import TodoSpec

/-!
# テストケースの生成 (`lake exe vectors`)

参照実装 (`TodoSpec.reference`) から「操作の列と、期待する画面」の表を作り、JSON で出す。
期待値は人も AI も書かない。証明済みのモデルが計算する。

- 網羅基準: 遷移網羅。空の一覧から 3 手以内に到達できる状態それぞれについて、そこへの最短の操作の列に
  すべての操作を 1 つずつ足した列を作る (どの状態でも、どの操作も 1 回は試す)。
  最初は「長さ 3 までのすべての列」(経路網羅) にしていたが、実装の「元に戻す位置」をわざと壊しても
  テストが落ちなかった (2 件追加 → 先頭を削除 → 元に戻す、の 4 手が要るため)。README の「網羅基準」を参照
- 未決定の箇所 (曖昧さ・欠け) で結果が分かれる列は、期待値を出さずに `skip` にする。
  どこが未決定かは手で印を付けず、読み方・埋め方の組み合わせ 4 通りで実行して、結果が分かれるかで決める
-/

open TodoSpec

def titles : List Title := [.a, .b, .empty]
def positions : List Nat := [0, 1]

def alphabet : List Event :=
  titles.map .add ++ positions.map .toggle ++
    positions.flatMap (fun i => titles.map (.edit i)) ++ positions.map .delete ++ [.undo]

/-- 状態を求めるための振る舞い。どの読み方・埋め方でも到達できる状態は変わらない範囲で使う -/
def explorer : Behavior := reference ⟨.nextOperation, .reject⟩

/-- 空の一覧から `depth` 手以内に到達できる状態と、そこへの最短の操作の列 (幅優先探索) -/
def reachable : Nat → List (State × List Event)
  | 0 => [(State.empty, [])]
  | n + 1 =>
    let prev := reachable n
    let next := prev.flatMap fun (s, es) => alphabet.map fun e => (explorer.step s e, es ++ [e])
    next.foldl (fun acc (s, es) => if acc.any (·.1 == s) then acc else acc ++ [(s, es)]) prev

/-- 遷移網羅のテストケース: 到達できる状態それぞれで、すべての操作を試す -/
def sequences (depth : Nat) : List (List Event) :=
  [] :: (reachable depth).flatMap fun (_, es) => alphabet.map (es ++ [·])

def choices : List Choice :=
  [⟨.nextOperation, .reject⟩, ⟨.nextOperation, .keepEmpty⟩, ⟨.untilNextDelete, .reject⟩, ⟨.untilNextDelete, .keepEmpty⟩]

def TodoSpec.Title.json : Title → String
  | .a => "\"a\"" | .b => "\"b\"" | .empty => "\"\""

def TodoSpec.Event.json : Event → String
  | .add t => s!"\{\"type\":\"add\",\"title\":{t.json}}"
  | .toggle i => s!"\{\"type\":\"toggle\",\"index\":{i}}"
  | .edit i t => s!"\{\"type\":\"edit\",\"index\":{i},\"title\":{t.json}}"
  | .delete i => s!"\{\"type\":\"delete\",\"index\":{i}}"
  | .undo => "{\"type\":\"undo\"}"

def TodoSpec.Todo.json (x : Todo) : String := s!"\{\"title\":{x.title.json},\"done\":{x.done}}"

def list (xs : List String) : String := "[" ++ ",".intercalate xs ++ "]"

/-- 観察できる結果 (一覧と件数) -/
def observe (c : Choice) (es : List Event) : List Todo × Nat :=
  let f := reference c
  let s := f.run State.empty es
  (s.todos, f.count s)

/-- 結果が分かれる理由。読み方だけ、埋め方だけを変えて比べる -/
def skipReasons (es : List Event) : List String :=
  let r1 := if [EmptyEditFilling.reject, .keepEmpty].any (fun e =>
      observe ⟨.nextOperation, e⟩ es != observe ⟨.untilNextDelete, e⟩ es)
    then ["SPEC-006 の「直後」が未決定 (Findings.undoAfter_ambiguous)"] else []
  let r2 := if [UndoReading.nextOperation, .untilNextDelete].any (fun u =>
      observe ⟨u, .reject⟩ es != observe ⟨u, .keepEmpty⟩ es)
    then ["編集で空のタイトルにしたときが未定義 (Findings.editToEmpty_gap)"] else []
  r1 ++ r2

def caseJson (n : Nat) (es : List Event) : String :=
  let id := s!"\"id\":\"case-{n}\",\"events\":{list (es.map Event.json)}"
  match skipReasons es with
  | [] =>
    let (todos, count) := observe ⟨.nextOperation, .reject⟩ es
    s!"\{{id},\"expected\":\{\"todos\":{list (todos.map Todo.json)},\"count\":{count}}}"
  | rs => s!"\{{id},\"skip\":{list (rs.map (s!"\"{·}\""))}}"

def main : IO Unit := do
  let seqs := sequences 3
  let cases := (seqs.zipIdx).map fun (es, n) => caseJson n es
  IO.println "{"
  IO.println "  \"generatedBy\": \"lake exe vectors (spec/lean/Vectors.lean). Do not edit.\","
  IO.println "  \"coverage\": \"transition coverage: every event from every state reachable within 3 events\","
  IO.println "  \"cases\": ["
  IO.println (",\n".intercalate (cases.map ("    " ++ ·)))
  IO.println "  ]"
  IO.println "}"
  let skipped := (seqs.filter fun es => !(skipReasons es).isEmpty).length
  IO.eprintln s!"cases: {seqs.length}, skipped (undecided spec): {skipped}"
