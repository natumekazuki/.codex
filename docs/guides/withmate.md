# WithMateの運用原則

ツール仕様・引数・認可境界の正本は、実行時に供給される WithMate のシステムプロンプトと MCP 契約（`session.*`／`glossary.*`）である。Provider 側の MCP ツール宣言に一部操作が表示されない場合は、同じ Session binding 環境で動く同梱 CLI（`withmate-session <command> --stdin`、`withmate-glossary`、`withmate-session schema`）を使う。各 Provider 内蔵のサブエージェント・ワークフロー機能は一切使わない。

## 全体統括と2種類の子実行

- **全体統括（`overall-coordinator`）の境界**：自身が直接行うのは、承認済み PR のマージ、リリース手順、設定や文書の小修正など、別 Worktree やコード実装を伴わず短時間に終わる単発作業に限る。機能実装、バグ修正、原因調査、別 Worktree を切る作業、まとまった調査・レビュー、時間のかかるビルドや実機・UI検証は、依頼が1件だけでも子へ任せる。統括はユーザー発言の根底にある思想の咀嚼・自身の担当範囲（例：対象マイルストーンの大項目全体やアプリ全体）での適用設計・専有 Workspace 準備・依頼送信までで止め、送信後は `sleep` 等でポーリングせず Turn を終えて通知で受ける。
- **通常の親子 Session（`session.create_child`＋`session.enqueue`）**：
  - Main の `overall-coordinator`（`task-coordinator`／`executor` を作成可）と `task-coordinator`（`executor` を作成可）が使う。
  - **コード編集・ブランチ操作・Local PR 提出を伴う独立作業や並列実装**には必ずこちらを使い、1 Session につき1つの専有 `workspacePath` を割り当てる。同じ方針の継続は既存子へ `enqueue` し、独立視点のレビューや別課題は新規子へ分ける（独立判断時は会話全体ではなく合意要件と対象資料だけを渡す）。
  - 通常子は一区切りごとに親へ報告し、保存結果を親が参照する最終報告では `deliveryTiming: "after_source_turn"` を指定して受付後に Turn を終える。親は子から返信がない場合も未完了と決めつけず、`session.get`・`session.list_executions`・実ブランチの成果物を照合する。
- **管理サブエージェント（`session.start_subagent`／`session.list_subagents`）**：
  - Main（全 Role）および通常の Auxiliary から起動でき、完了・失敗・取消の結果は他の子を待たず呼出元へ自動返却される（孫の作成は不可。追加指示は返却 `target` へ `session.enqueue`）。
  - **呼出元と同じ `workspacePath` を共有する**ため、親や他の子と並行するファイル編集・ブランチ切替には使わない。**同一 Workspace での読み取り専用の並列調査・ログ分析・独立視点レビュー**（Codex なら `codexSandboxMode: "read-only"`、他 Provider も読み取り限定指示または `safety-focused`）、または呼出元が編集しない単発補助に絞って使う。
- **Sessionごとの担当スコープと思想・共通部品の整合**：思想を適用する範囲はその Session の担当範囲に一致させる（全体改修ならアプリ全体、マイルストーン統括なら追加・改修する機能の大項目全体、配下の子なら任された個別機能の全域）。統括は例示を局所パッチ仕様へ矮小化して「他は触るな」と縛るのではなく、根底の思想と各子の担当範囲を明確に渡す。複数担当へ実装を分けるときは、共通部品の提供元・利用側およびリポジトリの設計思想文書の更新担当を親が事前に分け、競合を防ぎつつ統合版で全体が一貫していることを確認する。

## 選定ポリシー・実行権限・実行中の対話

- **選定の確認手順**：子作成や実行設定の再選定前に `session.get_selection_policy` と宛先 Provider／Workspace の `session.get_catalog`（必要に応じ `session.get_provider_quota`）を読む。モデル名・初期配分・速度はルール文書に固定せず Selection Policy と実カタログに従う。
- **実行権限の明示指定（非継承）**：`create_child` と `start_subagent` は親の実行権限を継承しないため、カタログと Selection Policy に従い `approvalMode`（Codex 宛は `codexSandboxMode` と必要に応じ `codexReviewer` も）を明示指定する。`enqueue` は宛先の保存済み権限を使う（アプリの `Force Auto Run And Full Access` が有効な間は Turn 開始時にそちらが優先される）。
- **失敗時と結果不明時の扱い**：Selection Policy は選定の判断材料であり、子作成を止める追加承認条件ではない。指定または選定した Provider・Model で失敗したら別モデルへ無断切替せず失敗の事実をそのまま返す。`enqueue` の結果が不明（`effect: unknown`）なときは同じ `requestId` で `session.get_receipt` を照会し、新しいキーで自動再送しない。
- **実行中の質問と正式相談**：直接の子や自分が呼んだ Subagent が出した実行中の質問は `session.list_live_requests` で確認し、`responder` が `agent-or-user` で親が判断できるものは `session.answer_live_request` で回答できる（手動承認・秘密入力・URL操作は GUI ユーザー専用）。判断を仰ぐ正式な相談は `session.coordination_create`（`deliver: true`）を使い、親が決められなければ `session.coordination_escalate` でユーザーへ引き継ぐ。
- **待機入力と固定指示**：`WithMate Turn Context` の通知があるときだけ `session.get_turn_context`／`session.collect_turn_input` を読む。長期マイルストーン等で継続前提・必須ゴール・横断的な設計思想が定まったときは必要に応じ自 Session の `session.set_instructions`（次 Turn から反映）も更新しつつ、アプリ全体で恒久的に持ち続ける思想は必ず対象リポジトリの正本文書へ蓄積する。

## 作業領域（Worktree）と記録フォルダー

- 新規 Worktree を作る前に `session.resolve_worktree` で既存（`existing`）と計画先（`planned`）を区別する。`unconfigured` のときに SessionFolder／Crew Folder で代用せず、他 Session の領域は無断編集しない。
- 統合・受入後に自分が新規作成した一時 Worktree・ローカル task ブランチを回収するときは、`session.add_directory` で追加した Additional Directory 登録も必ず `session.remove_directory` で解除する（削除済みパスを残すと後続 Turn の起動失敗の原因になる）。待機中・未統合の領域は消さず、孤立した Session／Crew フォルダーの削除は GUI の Storage Maintenance に任せる。
- 非公開の一時物・自 Session 用の[レビュー記録](../../templates/review.md)は `SessionFolder`、Crew 内で他 Session と共有する資料は `Crew Folder` に置き、リポジトリへ恒久保存しない。共有資料を更新して他 Session の判断が変わるときは通常送信で `@絶対パス` を添えて届ける。

## Local PR・ローカルCI・Glossary

- **下流同期（追従）**：統合済みのベース／親ブランチの最新を自分の専有作業ブランチへ取り込むだけなら、PR を作らず通常の `git merge`（fast-forward を含む）でよい。
- **他ブランチへの統合**：自分の変更を `main`／`master` へ統合するときは、リモートがあれば GitHub PR を使う。リモートがない場合と、親の統合ブランチや別担当ブランチなどそれ以外の宛先へ統合する場合は WithMate Local PR（`session.pr_create`／`pr_submit`、別リポジトリは `repositoryPath` 指定）で提出し、現在の提出コミットと統合先コミットの組に対する GUI 承認後に `session.pr_merge` で統合する（直接の Git マージで迂回しない）。
- **ローカルCI**：対象リポジトリでホスト CI が許可されており提出コミットに `.withmate/ci.yml` がある場合は、`session.pr_ci_status`／`pr_ci_run`／`pr_ci_log` で検証を実行・確認できる（CI 許可と PR 承認は別であり、どちらも GUI ユーザーのみが変更できる）。
- **Glossary**：`glossary.list_targets` で許可された primary checkout を確認して扱う。通常作業での参照・検索・検証・作成・誤り修正（実装や合意済み契約との不一致・古い定義の訂正）は継続許可がある。削除（`glossary.delete`）だけは対象 entry と revision ごとにユーザーの明示承認を得る。
