import TodoSpec.Reference

/-!
# 形式化で見つかった、仕様書の問題点

それぞれを「定理」として証明する。証明が通っている限り、問題は主観ではなく事実として残る。
仕様書が直れば、定理の主張が成り立たなくなる (またはモデルを直す必要が出る) ので、問題点の一覧が古くならない。

| 種類 | 意味 | 誰が対応するか |
| --- | --- | --- |
| 矛盾 | 2 つの文を同時に満たす振る舞いが存在しない | 文書を直す |
| 曖昧さ | 文の読み方で結果が変わる | PO が決める |
| 欠け | 文書が書いていない状況があり、埋め方で結果が変わる | PO が決める |
-/

namespace TodoSpec.Findings

open TodoSpec Items

/-- 完了した TODO が 1 つだけある状態 -/
def oneDone : State := ⟨[⟨.a, true⟩], none⟩

/-- **矛盾** (SPEC-008 と SPEC-009)。
    件数を「未完了の数」にすると、完了した TODO が一覧にあるとき「一覧に表示している数」と一致しない。
    どんな振る舞い `f` でも両方は満たせない -/
theorem count_contradiction : ∀ f : Behavior, countUndone f → ¬ countShown f := by
  intro f h8 h9
  have h := (h8 oneDone).symm.trans (h9 oneDone)
  simp [undoneCount, oneDone] at h

/-- 「直後」の読み方が分かれる操作: 削除して、別の TODO を追加してから、元に戻す -/
def undoAfterAdd : List Event := [.delete 0, .add .b, .undo]

/-- **曖昧さ** (SPEC-006 の「直後」)。
    どちらの読み方でも仕様の項目はすべて満たす (`reference_satisfies`) が、
    削除 → 追加 → 元に戻す、の結果が変わる -/
theorem undoAfter_ambiguous (e : EmptyEditFilling) :
    (reference ⟨.nextOperation, e⟩).run ⟨[⟨.a, false⟩], none⟩ undoAfterAdd =
      ⟨[⟨.b, false⟩], none⟩ ∧
    (reference ⟨.untilNextDelete, e⟩).run ⟨[⟨.a, false⟩], none⟩ undoAfterAdd =
      ⟨[⟨.a, false⟩, ⟨.b, false⟩], none⟩ := by
  cases e <;> decide

/-- **欠け** (編集で空のタイトルにしたとき)。
    SPEC-002 は追加のときだけ空を禁じていて、編集のときはどの文にも書かれていない。
    どちらの埋め方でも仕様の項目はすべて満たす (`reference_satisfies`) が、結果が変わる -/
theorem editToEmpty_gap (u : UndoReading) :
    (reference ⟨u, .reject⟩).step ⟨[⟨.a, false⟩], none⟩ (.edit 0 .empty) =
      ⟨[⟨.a, false⟩], none⟩ ∧
    (reference ⟨u, .keepEmpty⟩).step ⟨[⟨.a, false⟩], none⟩ (.edit 0 .empty) =
      ⟨[⟨.empty, false⟩], none⟩ := by
  cases u <;> decide

end TodoSpec.Findings
