// TODO をサーバーに保存する同期の設計 (技術仕様)。
//
// Lean (spec/lean) が扱うのは「何をすべきか」(仕様)。そこでは「追加」は一瞬で終わる 1 つの操作だった。
// 実際には、追加はサーバーへのリクエストになり、通信中・応答待ち・再送・紛失という途中の状態がある。
// この途中の状態の組み合わせで仕様 (SPEC-010) に反する実行がないかを、TLC / シミュレータで全部調べる。
//
// 2 つの設計を書き、同じ性質で検査する。
//   step         : 単純な設計。応答が来なければ同じ内容を再送する。サーバーは届いた順に保存する
//   stepWithKey  : 冪等キーの設計。追加ごとに一意なキーを付け、サーバーは同じキーを 2 回保存しない
//
// 状態が無限に増えないよう、モデルの範囲を決めている: 追加は 2 回まで、1 つの追加の送信は 3 回まで。
module TodoSync {
  /// モデルの範囲: 利用者の追加の回数
  pure val MAX_ADDS = 2
  /// モデルの範囲: 1 回の追加あたりの送信 (初回 + 再送) の回数
  pure val MAX_SENDS = 3

  /// 通信中のリクエスト。add は何回目の追加か、attempt は何回目の送信か
  type Request = { add: int, attempt: int }

  /// 利用者が行った追加 (0, 1, ...)
  var added: Set[int]
  /// ネットワーク上にあるリクエスト
  var inflight: Set[Request]
  /// 追加ごとの送信回数
  var sends: int -> int
  /// 端末が成功の応答を受け取った追加
  var acked: Set[int]
  /// サーバーに保存された TODO。検査のため、どの追加から作られたかを記録する
  var server: List[int]

  action init = all {
    added' = Set(),
    inflight' = Set(),
    sends' = Map(),
    acked' = Set(),
    server' = [],
  }

  /// 利用者が TODO を追加する。端末はサーバーへ送信する
  action userAdd = {
    val a = added.size()
    all {
      a < MAX_ADDS,
      added' = added.union(Set(a)),
      inflight' = inflight.union(Set({ add: a, attempt: 0 })),
      sends' = sends.put(a, 1),
      acked' = acked,
      server' = server,
    }
  }

  /// 応答が来ないうちに時間切れになり、端末が同じ追加を再送する。
  /// @assumption 端末は応答を一定時間待ち、来なければ再送する (よくある HTTP クライアントの再試行)
  action retry = {
    nondet a = added.oneOf()
    all {
      not(acked.contains(a)),
      sends.get(a) < MAX_SENDS,
      inflight' = inflight.union(Set({ add: a, attempt: sends.get(a) })),
      sends' = sends.set(a, sends.get(a) + 1),
      added' = added,
      acked' = acked,
      server' = server,
    }
  }

  /// 単純な設計: リクエストがサーバーに届くと、そのまま保存して応答する
  action deliver = {
    nondet r = inflight.oneOf()
    all {
      server' = server.append(r.add),
      inflight' = inflight.exclude(Set(r)),
      acked' = acked.union(Set(r.add)),
      added' = added,
      sends' = sends,
    }
  }

  /// 冪等キーの設計: 同じ追加 (キー) がすでに保存されていれば、保存せずに成功だけ応答する
  action deliverWithKey = {
    nondet r = inflight.oneOf()
    all {
      server' = if (server.foldl(false, (found, x) => found or x == r.add)) server else server.append(r.add),
      inflight' = inflight.exclude(Set(r)),
      acked' = acked.union(Set(r.add)),
      added' = added,
      sends' = sends,
    }
  }

  /// 通信が不安定で、リクエストが失われる
  action lose = {
    nondet r = inflight.oneOf()
    all {
      inflight' = inflight.exclude(Set(r)),
      added' = added,
      sends' = sends,
      acked' = acked,
      server' = server,
    }
  }

  action step = any { userAdd, retry, deliver, lose }
  action stepWithKey = any { userAdd, retry, deliverWithKey, lose }

  /// 1 回の追加で、同じ TODO が二重に作られてはならない。
  /// @cites SPEC-010 (「通信が不安定でも、1 回の追加で同じ TODO が二重に作られてはならない」)
  val noDuplicate = added.forall(a => server.select(x => x == a).length() <= 1)

  /// サーバーには、利用者が追加したものしか保存されない。
  /// @inferred 仕様に文は無いが、noDuplicate が自明に成り立たないことを確かめるための健全性の性質
  val noPhantom = server.foldl(true, (ok, x) => ok and added.contains(x))
}
