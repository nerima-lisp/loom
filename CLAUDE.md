# Claude Code 向けの作業規則（loom）

loom は SBCL 上の Emacs 風ターミナルエディタ。作者が `EDITOR=loom` で毎日使えることが目標。

このファイルの前半は、loom で常に成り立つ規則。最後の節は、進行中の版の作業にだけ当てはまる規則。

## まず読む

- `docs/src/project/development.org`（ビルド・テスト・jj の作法。このファイルより優先）
- `docs/src/reference/architecture.org`（core とスライスの境界）
- `docs/src/notes/command-path-scenarios.org`（受け入れ導線の書き方）

## 進め方

1. 依頼文に入っているタスクの仕様だけを実装する。仕様にないことは足さない。
2. 実装の前に受け入れ導線を書く。導線は所有スライスの `t/paths.sexp` と `t/e2e/scenarios/command-paths.json`
   （例: `packages/feature/files/t/paths.sexp`。JSON が無ければ作る）に、新しいコマンドの ID はそのスライスの
   `t/command-ids.lisp` に足す。書いた導線が main で失敗する出力を報告に残す。
3. 変更は依頼の仕様・担当範囲・明示の許可に閉じる。
   自分のスライスの中で追加だけで済む隣のファイルの変更（シナリオの JSON への記録、package への export、
   テスト用の補助）は、依頼が許可したパスに載っていなくても認める。報告に、そのファイルと理由を書く。
4. 既存テストの期待値は、仕様が直接に引き起こす追従に限って変えてよい。例: 導線を足したことで変わる導線の件数の assert、
   仕様で移した欄を読む参照先、仕様で足した記号の export 一覧。変えたテストごとに、どの要件から決まるかを報告に書く。
5. 境界テストの許可表（`boundary-allowlist.lisp`）は増やさない。
6. 新しいグローバルコマンドには `:help` と `:help-order` を付ける。ローカルコマンドは `:help nil`。キーは Emacs の既定どおり。
7. 次のときは、実装せずに止めて報告する。
   - 許可表を増やさないと書けない。
   - 仕様が求めていない既存の振る舞いについて、テストの期待値を変える必要がある。
   - 他のスライスの責務を変える必要がある。
   - 仕様と現状のソースが食い違う。

## 検証

```sh
jj status                      # 新規ファイルを snapshot して flake から見えるようにする
nix build
nix develop -c loom-test
nix run .#e2e -- --only <slice または scenario の一部>
nix run .#e2e -- --require-path-coverage
nix run .#e2e -- --benchmark-gate
nix fmt -- --ci
```

合格を主張するときは、exit status、選ばれたテストの件数、assert の数を書く。ベンチマークは変更の前と後を同じマシンで測る。

性能ゲート（初回画面 0.3 秒、入力→再描画 p95 50ms）を通らなくする変更は入れない。新しい I/O は、ファイルを開くとき、保存した後、
起動時、終了時に限る。描画とキー1打の経路では I/O をせず、外部プロセスも足さない。

## jj と push

- 1タスクを筋の通った小さなコミットに分ける。jj は `jj status` のように組み込みのコマンド名で使う。
- 依頼が明示した bookmark だけに push する。loom の main への push と着地は作者が行う。
- push の前に `gitleaks git --log-opts=<範囲> <repo>` を実行する。`jj git push` がフックに止められたら、
  拒否文が示す prefix を付け、単独のコマンドとして実行する。
- CI は `gh workflow run CI --ref <push した bookmark>` で流す。

## してはいけないこと

- `docs/src/notes/daily-driver-checklist.org` の `Author result` 列を埋める（作者の実機観測だけが証拠）
- git でコミット・ブランチ操作をする（記録は jj、git は読み取りだけ）
- `main` へ push する。依頼が明示した bookmark 以外に push する
- 他のセッションの jj workspace を動かす・消す
- テストを通すためにテストや導線を弱める。仕様が直接に引き起こす追従のほかに、テストの期待値を変える

## v0.3〜v0.5 の作業中の規則

- 各タスクの依頼文が指す仕様ファイルを基準とする。`docs/src/notes/design/decisions.org` の Q1〜Q9 は作者の決定済み。設定は一切追加せず、`init.lisp` の新しい変数、新しいオプション、環境変数による切り替えを追加しない。
- 無人実行の進行役は、担当が CI を緑にした `wp/<タスク ID>` を main に着地させてよい。担当は `wp/<タスク ID>` の bookmark だけを push し、`gh workflow run CI --ref wp/<タスク ID>` で CI を流す。担当は main に push しない。
- 依存キットの PR の結合・タグ・リリース公開と、loom の v0.3.0・v0.4.0・v0.5.0 のタグ・リリース公開は、進行役が行う。
- `:help-order` は 50〜62 を使う。ローカルコマンドは `:help nil`。
- ワークスペースは `<repo>.git/.worktrees/<v03|v04|v05>-<小文字のタスク ID>` の形にする。
- change の説明は `feat(<slice>): <要約> (<タスク ID>)` の形にする。
- 共有ファイルのうち `loom.asd` の `:depends-on` と `:in-order-to`、`t/unit/boundary-architecture-test.lisp` のスライスの表、`t/e2e/scenarios/__init__.py` の import、各スライスの `t/paths.sexp`・`t/command-ids.lisp`・`t/e2e/scenarios/command-paths.json` は、どのタスクも自分の行を足すことだけはしてよい。既存の行は所有するタスクだけが変える。
- 「描画とキー1打の経路では外部プロセスを足さない」は、文字の入力や移動のように打鍵ごとに走る経路を指す。利用者が明示して呼ぶコマンド（`C-x g`、`M-!`、Git ステータスの `s`・`u`・`=`・`k`・`g`、`M-|`）が外部プロセスを走らせるのは禁止に当たらない。
- 既存テストの期待値は、要件が直接に引き起こす追従に限って変えてよい。変更した期待値ごとに、該当する要件を報告する。
- 「進め方」7 の停止条件を保つ。他のタスクが所有するファイルの既存行を書き換える必要がある場合も、「他のスライスの責務の変更」に含める。
