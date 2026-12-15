# WithMateの運用原則

ツール仕様・引数・認可境界は、実行時に供給される WithMate のシステムプロンプトと MCP 契約（`session.*`／`glossary.*`）を正本とする。Provider 側の MCP ツール宣言に一部操作が表示されない場合は、同じ Session binding 環境で動く同梱 CLI（`withmate-session <command> --stdin`、`withmate-glossary`、`withmate-session schema`）を使う。作業範囲とユーザー承認は[共通作業規約](../../AGENTS.md)に従う。

## 全体統括と依頼担当

- **全体統括**（`overall-coordinator`）は会話内の既知情報で答え、委譲・状況把握に必要な最小限の Session 操作を行う。依頼先を決めるための調査も先に委譲し、コード・ログ・外部資料の確認、実装・テスト、詳細レビュー、PR 提出・再提出、統合・リリースは依頼担当に任せる。根拠が足りなければ担当に再調査を頼む。
- **依頼担当**は合意した案件を完了まで持つ。個別統括（`task-coordinator`）は調査・設計、作業の分担と受入、レビュー調整、指摘の採否、差し戻し、PR 対応を担う。コード編集・別 Worktree での作業・実機検証は実装担当（`executor`）に任せる。実装担当だけで完結する依頼なら、個別統括を挟まず、実装担当が依頼担当として受入や PR 対応まで担う。
- **委譲と途中の訂正**：通常委譲でも途中の訂正（Steer を含む）でも、全体統括は[共通作業規約](../../AGENTS.md#withmate-での作業)に沿い、担当ごとに必要な内容を伝える。口調や感情表現、発言番号や内部 ID は必要がなければ添えず、指定文言やエラー原文、対象特定や承認照合など、正確さが必要な箇所は原文や参照を残す。伝え方を変えても、要件・訂正の意味や承認範囲は変えない。
- **委譲時の引き継ぎ**：合意要件・訂正・対象外・許容済みの事象、対象版や参照先、既知の設計前提・検証結果を必要に応じて渡す。担当自身が資料や実装を確認して根本原因と波及範囲を判断し、分担時は共通機構と利用側の担当を揃え、同種箇所の漏れを防ぐ。
- **独立レビュー**：依頼担当は変更の影響とリスクから独立レビューの要否を判断し、必要な人数は Selection Policy に従う。実装担当とも他のレビュー担当とも異なる新しいコンテキストを持つ読み取り専用の管理サブエージェントに、同じ対象を個別に評価させる。Local PR の場合は同じ提出版の `session.pr_diff` の `mode: "full"` を評価させる。他のレビュー担当の指摘は先に見せず、全結果が揃ってから依頼担当が突き合わせる。
- **受入**：依頼担当は[レビュー基準](development.md#レビューと修正)に沿って指摘の採否を判断する。統合先ベースとの全体差分と、UI なら実画面を確認し、不足は差し戻して再検証する。統合判断に関わる指摘・採否・対応は該当版の PR コメントに記録する。技術的な受入を全体統括に戻さない。
- **進行と報告**：委譲後は待機やポーリングをせず Turn を終え、通知で再開する。調査・レビュー・CI・PR の通常進捗や自動通知を担当から逐一送らず、全体統括も逐一再報告を求めない。合意内の技術的な問題は依頼担当が扱う。全体統括へは承認依頼などユーザー判断が必要な事項、重要な阻害、成果を伝え、明示的に求められたときは状況を報告する。全体統括は報告をそのまま中継せず、ユーザーの目的に照らして自分の判断を伝える。

## 2種類の子実行

- **通常の親子 Session（`session.create_child`＋`session.enqueue`）**：
  - Main の `overall-coordinator`（`task-coordinator`／`executor` を作成可）と `task-coordinator`（`executor` を作成可）が使う。
  - **コード編集・ブランチ操作・Local PR 提出を伴う独立作業や並列実装**には必ずこちらを使い、1 Session につき1つの専有 `workspacePath` を割り当てる。同じ案件の継続は既存子へ `enqueue` し、独立した別課題は新規子へ分ける。
  - 保存結果を親が参照する最終報告では `deliveryTiming: "after_source_turn"` を指定し、受付後に Turn を終える。返信がないだけで未完了と決めつけず、必要に応じて `session.get`・`session.list_executions` や担当への照会で状況を確かめる。
- **管理サブエージェント（`session.start_subagent`／`session.list_subagents`）**：
  - Main（全 Role）および通常の Auxiliary から起動でき、完了・失敗・取消の結果は他の子を待たず呼出元へ自動返却される（孫の作成は不可。追加指示は返却 `target` へ `session.enqueue`）。
  - **呼出元と同じ `workspacePath` を共有する**ため、親や他の子と並行するファイル編集・ブランチ切替には使わない。**同一 Workspace での読み取り専用の並列調査・ログ分析・独立視点レビュー**（Codex なら `codexSandboxMode: "read-only"`、他 Provider も読み取り限定指示または `safety-focused`）、または呼出元が編集しない単発補助に絞って使う。
- **実装担当の判断**：合意した担当範囲では原因から直し、関連箇所も検証する。担当外への波及や未合意の廃止・契約変更・設計ベースの見直しが必要なら、根拠と代案を添えて親へ相談する。

## 選定ポリシー・実行権限・実行中の対話

- **選定の確認手順**：子作成・管理サブエージェントの起動・実行設定の再選定の前に `session.get_selection_policy` と宛先 Provider／Workspace の `session.get_catalog`（必要に応じ `session.get_provider_quota`）を読む。モデル名・初期配分・速度はルール文書に固定せず Selection Policy と実カタログに従う。Selection Policy は選定の判断材料であり、子作成を止める追加承認条件ではない。
- **レビュー担当の選定**：Selection Policy の異系統の指定は推奨として扱い、利用できる範囲で実装担当や他のレビュー担当と Provider やモデルの系統が異なる候補を優先する。同じ Provider・同じモデルでも、別のコンテキストで独立に評価する担当は必要人数に数える。選定前に推奨候補の利用枠不足が分かっている場合は、枠の回復を待たず、上の手順で条件を満たす候補を選ぶ。選定時も再選定時も、ユーザーが明示した必須指定と、権限・費用・情報取扱いの条件は緩めない。条件を満たす候補がなければ、その旨を報告して相談する。
- **実行権限の明示指定（非継承）**：`create_child` と `start_subagent` は親の実行権限を継承しないため、カタログと Selection Policy に従い `approvalMode`（Codex 宛は `codexSandboxMode` と必要に応じ `codexReviewer` も）を明示指定する。`enqueue` は宛先の保存済み権限を使う（アプリの `Force Auto Run And Full Access` が有効な間は Turn 開始時にそちらが優先される）。
- **失敗時の扱い**：指定または選定した Provider・モデルで実行に失敗した場合は、無断で別の Provider・モデルに切り替えず、失敗の事実を報告する。ただし、委譲したレビューが利用枠不足で失敗したと確定した場合に限り、上の選定手順と条件に従ってレビュー担当を再選定できる。
- **結果不明時の扱い**：操作の結果が不明な間は、重複する操作を行わず結果を確認する。`enqueue` の結果が不明（`effect: unknown`）なときは同じ `requestId` で `session.get_receipt` を照会し、新しいキーで自動再送しない。
- **実行中の質問**：直接の子や自分が呼んだ Subagent が出した実行中の質問は `session.list_live_requests` で確認し、`responder` が `agent-or-user` で親が判断できるものは `session.answer_live_request` で回答できる（手動承認・秘密入力・URL操作は GUI ユーザー専用）。
- **共有と正式な相談**：情報共有や決定済みの連絡は通常送信で行い、回答が必要な未決事項は決定済みとして伝えない。正式な相談には `session.coordination_create` を使う。ユーザー本人の判断が必要なら `respondent: { kind: "user" }` を指定する。実際の呼出元が判断できるなら、その呼出元を回答者にして `deliver: true` で届ける。回答者が判断できないと分かったら、新しい相談を作らず、回答者が `session.coordination_escalate` で同じ相談をユーザーへ引き継ぐ。正式な相談などですでに親に届いた要点は重ねて送らない。
- **待機入力と Session `Instructions`（方針専用・作業メモ禁止）**：`WithMate Turn Context` の通知があるときだけ `session.get_turn_context`／`session.collect_turn_input` を読む。`session.set_instructions`（次 Turn から反映）はその Session を通して今後の作業判断に継続して効かせる**方針・考え方・判断基準**だけを注入する枠であり、個別タスクの進捗・ToDo・残件・ブランチや PR／Issue 番号・一時的な調査結果などの**作業メモは一切入れない**（作業メモが必要なときは下の `SessionFolder`／`Crew Folder` にファイルとして置く）。自身に注入されている `Instructions` に完了済みタスクの前提や役目を終えた条件が残っていたら放置せず `session.set_instructions` で全文を見直して削り、継続すべき固有の方針がなくなれば空文字（`""`）でクリアする（`session.get_instructions` は更新・整理が必要なときだけ読み、毎 Turn 機械的に呼ばない）。
- **ホストコマンド**：書き込み可能な自分の Main／通常の Auxiliary から、非対話コマンドと作業先の絶対パス（`cwd`）を確認して実行する。Provider のサンドボックス外で、WithMate を起動した OS ユーザーの権限で動く（Windows は `cmd.exe`）。Provider の権限制限や承認を迂回するために使わない。
- **即時実行と予約**：ホストコマンドの即時実行には `session.command_run`、予約には `session.schedule_create` を使う。予約の `input` には通常 Turn なら `userMessage`、コマンドなら `command` と `cwd` を指定する。定期予約の変更もユーザーの依頼または明示合意がある場合に限る。
- **予約の有効期間**：端末のローカル時刻で依頼された単発の日時・Cron 式は UTC に換算する。期間が指定されたら `session.schedule_create`／`session.schedule_update` で開始日時 `startsAt`・終了日時 `endsAt` も UTC で渡す。片方だけでも指定でき、両端と同時刻の予定も含む。更新時は解除する側に `null` を指定する。
- **結果の確認**：受付は完了ではない。コマンドの完了通知（既定は成功・失敗の両方）を待つだけなら Turn を終え、通知で始まる通常 Turn で終了状態と `SessionFolder` のログを確認する。受付や停止の結果が不明なら、`session.command_get` に同じ `executionId`（即時実行では `requestId`）を渡して状態を確認し、重複実行しない。
- **取消と停止**：予約の一時停止・取消は将来分だけに効く。受付済みのコマンドは待機中なら `session.command_cancel`、実行中なら `session.command_stop` で停止を要求し、`session.command_get` で確定を確認する。取消・停止が確定した場合は Session は再開しない。

## 作業領域（Worktree）と記録フォルダー

- `repositoryId` は `session.repository_list` で固定 ID を確認し、パスから推測しない。連結 Worktree は同じ ID、別の clone は別 ID として扱う。登録（`session.repository_register`）と登録先変更（`session.repository_move`）はユーザーの明示依頼に限る。移動後は既存 ID の登録先を変更する。この操作はファイルの移動や別 ID との履歴統合を行わない。
- 新規 Worktree を作る前に `session.resolve_worktree` で既存（`existing`）と計画先（`planned`）を区別する。`unconfigured` のときに SessionFolder／Crew Folder で代用せず、他 Session の領域は無断編集しない。
- 統合・受入後に自分が新規作成した一時 Worktree・ローカル task ブランチを回収するときは、`session.add_directory` で追加した Additional Directory 登録も必ず `session.remove_directory` で解除する（削除済みパスを残すと後続 Turn の起動失敗の原因になる）。待機中・未統合の領域は消さず、孤立した Session／Crew フォルダーの削除は GUI の Storage Maintenance に任せる。
- Turn や Compaction をまたぐ**作業メモ・進行整理・一時的な調査記録**および自 Session 用の[レビュー記録](../../templates/review.md)は自 Session 限りなら `SessionFolder`、親子・他 Session と共有するなら `Crew Folder` にファイルとして置き、Session の `Instructions` やリポジトリへ混ぜない。共有資料を更新して他 Session の判断が変わるときは通常送信で `@絶対パス` を添えて届ける。

## Local PR・ローカルCI・Glossary

- **下流の追従**：すでに統合済みのベース／親ブランチの最新を自分の専有作業ブランチへ取り込むだけなら、PR を作らず通常の `git merge`（fast-forward を含む）でよい。自分の変更を他ブランチに入れる操作とは区別する。
- **提出とレビュー**：統合を伴う変更は、実装担当の検証後、後続変更を重ねる前に Local PR（`session.pr_create`／`pr_submit`）を提出する。対象を明示して作成するときは `repositoryPath` を指定する。提出版をレビューし、修正したら再検証して同じ PR に再提出し、新版の全体差分を再レビューする。提出とユーザーへの承認依頼は別であり、提出は統合や外部送信の承認ではない。レビュー・対応済みの最新版だけを承認依頼またはリモート引き渡しに進める。
- **ローカル統合**：Session がローカル統合を任された場合に限り、現行の提出コミットと統合先コミットの組への有効な GUI 承認が、その組のマージ指示を兼ねる。自動マージではなく、依頼担当が最新状態を確認し、提出版の技術的な受入と必要な検証が済み、競合などの阻害や明示的な保留がなければ、追加の合図を待たず同じ Local PR から統合する。承認が取り消されたり対象が変わったりした場合は、以前の承認で進めない。直接の Git マージで迂回しない。
- **リモート引き渡し**：ユーザー本人がリモートでマージする場合はローカル統合を行わず、外部 push・外部 PR 作成の明示承認を得る。外部へ送る前に、実際のリモート統合先に対する提出コミットと全体差分がレビュー済みの Local PR 版と一致することを照合する。外部 PR 作成後も実際に提示されるコミットと全体差分の一致を確認してから引き渡し、外部 PR URL とレビュー済みの版・コミットを Local PR のコメントに残す。ベース側の変更や追加修正で全体差分が変わった場合は、実際の統合先を比較先にして同じ Local PR に再提出・再レビューする。現行の手順で必要な版を用意できなければ、引き渡さず相談する。Local PR は再 Open できないため引き渡し時には閉じず、リモートでのマージを確認後、結果を記録して Close する。
- **依存する Local PR**：親 PR の作成時に提出元ブランチを `sourceBranch` に明示する。子 PR の比較先はそのブランチとし、先端が親の提出コミットと一致することを確認する。親の統合までは差分確認に限り、比較先にはマージしない。親のローカル統合先が子の実際の統合先に対応し、`session.pr_get` の `review.state` が `parent-merged` になったら、`review.parent.targetBranch` を `targetBranch` に指定し、同じ子 PR を `session.pr_submit` で再提出する。リモートでの親のマージは WithMate の `parent-merged` にならない。親の統合方法を問わず、親が子の実際の統合先に取り込まれたことを確認し、その統合先を比較先にした子の提出版の全体差分を `session.pr_diff` の `mode: "full"` でレビューしてから、子の統合方法に従って「ローカル統合」または「リモート引き渡し」に進む。現行の手順でその版を用意できなければ、旧版では進めず相談する。
- **通知と受入**：承認・取消、競合予測、統合先の変更、親 PR の統合を通知された提出担当は `session.pr_get` で最新状態を確認し、依頼担当が別なら統合判断に関わる変更を伝える。通知自体は承認ではなく、受入と統合の判断・実行は依頼担当が担う。全体統括にも通知が届いた場合、同じ確認や処理を繰り返さない。
- **承認対象**：`session.pr_get` の `review.approvalTarget`（提出コミットと統合先コミットの組）と `review.approved` で現在の承認を確認する。`target-advanced` なら再提出せず、新しい組で改めて GUI 承認を受ける。提出元の変更・競合・履歴変更などは原因を調べ、必要に応じて修正・再提出する。統合時は確認した統合先コミットを `session.pr_merge` の `expectedTargetCommit` に指定する。
- **本文と差分**：再提出時も `description` は[PR 本文の基準](development.md#pr本文と統合リリース)に従い、統合先ベースとの全体差分の説明と最新の証拠を保つ。版ごとの変更履歴や指摘対応は `session.pr_comment` に分ける。差分確認・レビューは `session.pr_diff` の `mode: "full"`（マージベースとの全体差分）で行い、`mode: "previous"` は直前指摘の反映を補助確認するときだけ使う。
- **ホスト CI**：CI の許可と PR の承認は別で、どちらも GUI ユーザーだけが変更できる。CI はリポジトリの固定 ID と提出コミットの `.withmate/ci.yml` の内容（Git blob ID）の組ごとに許可する。許可済みの定義は同じリポジトリの別ブランチ・別 PR でも使える。OS ユーザー権限で動くため、許可判定に含まれない呼び出し先スクリプトの変更にも注意する。
- **CI の実行**：`session.pr_ci_status` で定義が有効かつ許可済みと確認してから `session.pr_ci_run` で実行し、同じ版の実行状態とログ（`session.pr_ci_log`）を確認する。有効な定義が `allowed: false` の場合や `CI_NOT_ALLOWED` が返った場合は GUI での許可を待ち、自動再試行しない。
- **Glossary**：`glossary.list_targets` で許可された primary checkout を確認して扱う。通常作業での参照・検索・検証・作成・誤り修正（実装や合意済み契約との不一致・古い定義の訂正）は継続許可がある。削除（`glossary.delete`）だけは対象 entry と revision ごとにユーザーの明示承認を得る。
