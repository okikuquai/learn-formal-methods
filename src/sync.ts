// TODO をサーバーに保存する同期 (spec/quint/TodoSync.qnt の設計を実装したもの)。
//
// ネットワークは本物ではなく、届ける・失う・時間切れを手で起こせるシミュレーションにしている。
// Quint のモデルの action と 1 対 1 に対応させてあるので、Quint の反例をそのまま再生できる
// (tests/sync.test.ts)。

export type Request = {
  /** 何回目の追加か (Quint の add) */
  add: number;
  /** 何回目の送信か (Quint の attempt) */
  attempt: number;
  title: string;
  /** 冪等キー。キーを使う設計のときだけ付ける */
  key?: string;
};

export type ServerTodo = { title: string; add: number };

export class SyncSimulation {
  /** 利用者が行った追加のタイトル (Quint の added) */
  readonly added: string[] = [];
  /** ネットワーク上にあるリクエスト (Quint の inflight) */
  inflight: Request[] = [];
  /** 追加ごとの送信回数 (Quint の sends) */
  readonly sends = new Map<number, number>();
  /** 成功の応答を受け取った追加 (Quint の acked) */
  readonly acked = new Set<number>();
  /** サーバーに保存された TODO (Quint の server) */
  readonly server: ServerTodo[] = [];
  private readonly seenKeys = new Set<string>();

  /**
   * @param useKey true なら冪等キーの設計 (Quint の stepWithKey)、false なら単純な設計 (Quint の step)
   */
  constructor(readonly useKey: boolean) {}

  /** Quint の userAdd: 利用者が追加し、端末が送信する */
  userAdd(title: string): number {
    const add = this.added.length;
    this.added.push(title);
    this.sends.set(add, 1);
    this.inflight.push(this.request(add, 0));
    return add;
  }

  /** Quint の retry: 応答が来ないまま時間切れになり、同じ追加を再送する */
  retry(add: number): void {
    if (this.acked.has(add)) return;
    const n = this.sends.get(add) ?? 0;
    this.sends.set(add, n + 1);
    this.inflight.push(this.request(add, n));
  }

  /** Quint の deliver / deliverWithKey: リクエストがサーバーに届く */
  deliver(index: number): void {
    const [r] = this.inflight.splice(index, 1);
    if (!r) return;
    if (this.useKey && r.key) {
      // 冪等キーの設計: 同じキーはもう保存しない (SPEC-010)
      if (!this.seenKeys.has(r.key)) {
        this.seenKeys.add(r.key);
        this.server.push({ title: r.title, add: r.add });
      }
    } else {
      // 単純な設計: 届いたらそのまま保存する。再送が両方届くと二重になる
      this.server.push({ title: r.title, add: r.add });
    }
    this.acked.add(r.add);
  }

  /** Quint の lose: リクエストが失われる */
  lose(index: number): void {
    this.inflight.splice(index, 1);
  }

  /** SPEC-010 の検査 (Quint の noDuplicate) */
  hasDuplicate(): boolean {
    const adds = this.server.map((t) => t.add);
    return new Set(adds).size !== adds.length;
  }

  private request(add: number, attempt: number): Request {
    return {
      add,
      attempt,
      title: this.added[add],
      key: this.useKey ? `add-${add}` : undefined,
    };
  }
}
