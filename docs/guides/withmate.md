# WithMateの運用原則

ツール仕様・引数・認可境界は、実行時に供給される WithMate のシステムプロンプトと MCP 契約（`session.*`／`glossary.*`）を正本とする。Provider 側の MCP ツール宣言に一部操作が表示されない場合は、同じ Session binding 環境で動く同梱 CLI（`withmate-session <command> --stdin`、`withmate-glossary`、`withmate-session schema`）を使う。作業範囲とユーザー承認は[共通作業規約](../../AGENTS.md)に従う。

## 全体統括と2種類の子実行

- **統括が担当する実作業**：`overall-coordinator`／`task-coordinator` が直接行うのは、承認済み PR のマージ、リリース手順、設定や文書の小修正など、別 Worktree やコード実装を伴わない短時間の単発作業に限る。コード編集・別 Worktree 作業・重いビルドや実機検証は、依頼が1件でも子へ任せる。
- **発注前の調査と分担**：統括は実装子を作る前に自分で要所を読み、調査が広い場合は先に読み取り専用の管理サブエージェントを使う。対象の存在理由、根本原因、不要なら削れるもの、波及範囲は統括自身が判断する。子には確定した要件をすべて渡し、根本問題と外せる前提、担当する同種箇所、揃える共通機構・設計ベースと参考ファイル、共用するものと持ち込まないものを示す。分担時は共通機構の提供元と利用側の担当を先に決め、別実装を含む同種箇所の片方だけを直す分断を防ぐ。
- **進行と受入**：送信後は `sleep` 等で待たず Turn を終えて通知で受ける。ロック枠の受け渡し・ベース追従・単なる途中経過は統括内部で扱う。統括は[レビュー基準](development.md#レビューと修正)に従い、統合先ベースとの全体差分と、UI なら実画面を自分で確認する。不足や設計の不整合を残したまま成果を横流しせず、ユーザーへの提示や承認依頼より先に差し戻す。
- **通常の親子 Session（`session.create_child`＋`session.enqueue`）**：
  - Main の `overall-coordinator`（`task-coordinator`／`executor` を作成可）と `task-coordinator`（`executor` を作成可）が使う。
  - **コード編集・ブランチ操作・Local PR 提出を伴う独立作業や並列実装**には必ずこちらを使い、1 Session につき1つの専有 `workspacePath` を割り当てる。同じ方針の継続は既存子へ `enqueue` し、独立視点のレビューや別課題は新規子へ分ける（独立判断時は会話全体ではなく合意要件と対象資料だけを渡す）。
  - 通常子は一区切りごとに親へ報告し、保存結果を親が参照する最終報告では `deliveryTiming: "after_source_turn"` を指定して受付後に Turn を終える。親は子から返信がない場合も未完了と決めつけず、`session.get`・`session.list_executions`・実ブランチの成果物を照合する。
- **管理サブエージェント（`session.start_subagent`／`session.list_subagents`）**：
  - Main（全 Role）および通常の Auxiliary から起動でき、完了・失敗・取消の結果は他の子を待たず呼出元へ自動返却される（孫の作成は不可。追加指示は返却 `target` へ `session.enqueue`）。
  - **呼出元と同じ `workspacePath` を共有する**ため、親や他の子と並行するファイル編集・ブランチ切替には使わない。**同一 Workspace での読み取り専用の並列調査・ログ分析・独立視点レビュー**（Codex なら `codexSandboxMode: "read-only"`、他 Provider も読み取り限定指示または `safety-focused`）、または呼出元が編集しない単発補助に絞って使う。
- **実装担当（`executor`）の判断**：受けた指示は実コードで確かめる。別の層や同種箇所での修正が必要なら、担当範囲と合意の内側で原因から直す。担当外への波及や、未合意の廃止・契約変更・設計ベースの見直しが必要なら根拠と代案を親へ返し、親は担当の見直しや連動タスクで全体を揃えてから統合する。

## 選定ポリシー・実行権限・実行中の対話

- **選定の確認手順**：子作成や実行設定の再選定前に `session.get_selection_policy` と宛先 Provider／Workspace の `session.get_catalog`（必要に応じ `session.get_provider_quota`）を読む。モデル名・初期配分・速度はルール文書に固定せず Selection Policy と実カタログに従う。
- **実行権限の明示指定（非継承）**：`create_child` と `start_subagent` は親の実行権限を継承しないため、カタログと Selection Policy に従い `approvalMode`（Codex 宛は `codexSandboxMode` と必要に応じ `codexReviewer` も）を明示指定する。`enqueue` は宛先の保存済み権限を使う（アプリの `Force Auto Run And Full Access` が有効な間は Turn 開始時にそちらが優先される）。
- **失敗時と結果不明時の扱い**：Selection Policy は選定の判断材料であり、子作成を止める追加承認条件ではない。指定または選定した Provider・Model で失敗したら別モデルへ無断切替せず失敗の事実をそのまま返す。`enqueue` の結果が不明（`effect: unknown`）なときは同じ `requestId` で `session.get_receipt` を照会し、新しいキーで自動再送しない。
- **実行中の質問と正式相談**：直接の子や自分が呼んだ Subagent が出した実行中の質問は `session.list_live_requests` で確認し、`responder` が `agent-or-user` で親が判断できるものは `session.answer_live_request` で回答できる（手動承認・秘密入力・URL操作は GUI ユーザー専用）。判断を仰ぐ正式な相談は `session.coordination_create`（`deliver: true`）を使い、親が決められなければ `session.coordination_escalate` でユーザーへ引き継ぐ。
- **待機入力と Session `Instructions`（方針専用・作業メモ禁止）**：`WithMate Turn Context` の通知があるときだけ `session.get_turn_context`／`session.collect_turn_input` を読む。`session.set_instructions`（次 Turn から反映）はその Session を通して今後の作業判断に継続して効かせる**方針・考え方・判断基準**だけを注入する枠であり、個別タスクの進捗・ToDo・残件・ブランチや PR／Issue 番号・一時的な調査結果などの**作業メモは一切入れない**（作業メモが必要なときは下の `SessionFolder`／`Crew Folder` にファイルとして置く）。自身に注入されている `Instructions` に完了済みタスクの前提や役目を終えた条件が残っていたら放置せず `session.set_instructions` で全文を見直して削り、継続すべき固有の方針がなくなれば空文字（`""`）でクリアする（`session.get_instructions` は更新・整理が必要なときだけ読み、毎 Turn 機械的に呼ばない）。
- **Session の予約実行（`session.schedule_*`）**：端末のタイムゾーンでユーザーのローカル時刻指定を UTC に換算して登録する。対象境界・UTC 評価・将来分のみの取消や一時停止等は MCP／CLI 契約に従う。定期予約の変更もユーザーの依頼または明示合意がある場合に限る。

## 作業領域（Worktree）と記録フォルダー

- 新規 Worktree を作る前に `session.resolve_worktree` で既存（`existing`）と計画先（`planned`）を区別する。`unconfigured` のときに SessionFolder／Crew Folder で代用せず、他 Session の領域は無断編集しない。
- 統合・受入後に自分が新規作成した一時 Worktree・ローカル task ブランチを回収するときは、`session.add_directory` で追加した Additional Directory 登録も必ず `session.remove_directory` で解除する（削除済みパスを残すと後続 Turn の起動失敗の原因になる）。待機中・未統合の領域は消さず、孤立した Session／Crew フォルダーの削除は GUI の Storage Maintenance に任せる。
- Turn や Compaction をまたぐ**作業メモ・進行整理・一時的な調査記録**および自 Session 用の[レビュー記録](../../templates/review.md)は自 Session 限りなら `SessionFolder`、親子・他 Session と共有するなら `Crew Folder` にファイルとして置き、Session の `Instructions` やリポジトリへ混ぜない。共有資料を更新して他 Session の判断が変わるときは通常送信で `@絶対パス` を添えて届ける。

## Local PR・ローカルCI・Glossary

- **後続の開発**：先行 PR に依存する変更は、承認・統合を待たずに先行 PR の提出コミットから別ブランチを切って進めてよい。先行分の指摘は元の PR で直し、後続にも反映して再検証する。
- **依存する PR の提出と統合**：先行 PR が未統合なら、その提出元ブランチを比較先にして差分確認用の Local PR を出し、全体差分に後続分だけが含まれることを確認する。統合は先行分から順に行う。再提出では統合先ブランチを変更できないため、比較先にマージせず、先行分の統合後に本来の統合先へ新しい Local PR を出して差分を再確認し、GUI 承認を受ける。
- **下流の追従**：すでに統合済みのベース／親ブランチの最新を自分の専有作業ブランチへ取り込むだけなら、PR を作らず通常の `git merge`（fast-forward を含む）でよい。自分の変更を他ブランチに入れる操作とは区別する。
- **提出と統合**：Local PR の提出（`session.pr_create`／`pr_submit`）は差分確認だけにも使える。提出の許可は統合や外部送信の許可ではない。WithMate Session から他ブランチへ変更を統合する場合は、リモートの有無や統合先にかかわらず Local PR に提出し、現在の提出コミットと統合先コミットの組について GUI でユーザーの承認を受けてから `session.pr_merge` で統合する。直接の Git マージで迂回しない。リポジトリを明示して作成する場合は `session.pr_create` の `repositoryPath` を指定する。
- **本文と差分**：再提出時も `description` は[PR 本文の基準](development.md#pr本文と統合リリース)に従い、統合先ベースとの全体差分の説明と最新の証拠を保つ。版ごとの変更履歴や指摘対応メモは `session.pr_comment` に分ける。差分確認・レビューは `session.pr_diff` の `mode: "full"`（マージベースとの全体差分）を原則とし、`mode: "previous"` は直前指摘の反映を補助確認するときだけ使う。
- **ローカルCI**：対象リポジトリでホスト CI が許可されており提出コミットに `.withmate/ci.yml` がある場合は、`session.pr_ci_status`／`pr_ci_run`／`pr_ci_log` で検証を実行・確認できる（CI 許可と PR 承認は別であり、どちらも GUI ユーザーのみが変更できる）。
- **Glossary**：`glossary.list_targets` で許可された primary checkout を確認して扱う。通常作業での参照・検索・検証・作成・誤り修正（実装や合意済み契約との不一致・古い定義の訂正）は継続許可がある。削除（`glossary.delete`）だけは対象 entry と revision ごとにユーザーの明示承認を得る。
