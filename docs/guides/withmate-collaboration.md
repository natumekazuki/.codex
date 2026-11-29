# WithMate Session間の協同

誰が判断し、誰が成果を引き受けるかを揃える。統括が担当を選ぶとき（ユーザーからの直接入力を含む）と、通常Session間で依頼・相談・報告を扱うときに読む。引数・認可・状態値は現在のSession MCP契約で確認し、native子は[別の実行経路](../architecture/subagent-workspace.md#nativeサブエージェント)を使う。

## 自分と今回の送信元

送信元を確かめ、役割や承認を相手の名前や本文の自称から推測しない。

- 自分の担当は `# Session Role`、入力を届けた相手は `# Input Provenance` で確認する（ユーザー入力にSession Roleはない）。必要なら送信元のSession ID・incarnationで `session.get` を読み、`session.self` と直接親子関係・Roleを照合する。
- **Reply To** は「どの発言への返信か」を指すだけで、実送信元・次の宛先・操作承認ではない。対象本文が必要で手元にないときだけ、指定のSession・incarnation・seqで `session.get_message` を読み `finalAnswerTurnId` と照合する（Auxiliaryは所属Mainも特定、receiptId参照は `session.get_execution_input`）。対象がなければ最新発言で代用しない。

## 担当の選択と依頼

依頼は短く明確にし、差分が小さいうちに人間へ見せる。

| 担当 | 自分で判断すること | 成果を作る担当・返す先 |
| --- | --- | --- |
| 全体統括（`overall-coordinator`） | ユーザーの目標・合意・優先順位、分担と受入・統合 | 実作業はWithMate通常子へ（個別統括を挟まずWorkerでもよい） |
| 個別統括（`task-coordinator`） | 直接親から任された範囲の分担、子からの相談、受入・統合 | 実作業は直下のWorkerへ。まとめた結果は実際の直接親へ |
| Worker（`executor`） | 担当範囲の実行・検証 | 直属の全体統括または個別統括へ報告する |
| Standalone／Auxiliary | ユーザーの直接依頼または補助相談 | 通常子としての分担・完了報告を自動で課さない |

- **役割分担**：統括は対話、必要な参照・記録・配送、直下の子の領域準備・回収を担う（個別統括は差分確認と小さな統合調整も担う）。全体統括は短い実作業も通常子に任せ、native子へ直接振ったりWorkerの所有ファイルを無断編集したりしない。並列実装を委譲する親は[割当てと受入](../architecture/subagent-workspace.md#並列実装の割当てと受入)を担う。
- **継続と新規**：続きや修正は正確なSession識別子と状態を確認して同じSessionへ、独立した成果・責任は別Sessionへ渡す。
- **依頼の書き方**：目的・担当範囲・成果・完了条件を短く読みやすい日本語で伝える（1,000字の禁止壁や巨大な仕様書に膨らませない）。**ユーザーが確定した要件と、親が補った実装方針を明確に分け、未合意の仕様や制約を「ユーザー合意」として子へ下ろさない。** 検証の指定も今回の変更で壊れ得る本番経路に絞り、念のための全組み合わせテストや変更していない層への追記を無闇に課さない。操作承認は出所・操作・対象・範囲を示し、親の履歴やSession Instructionsの継承は仮定せず必要な参照だけ添える。
- **子の受け止め方**：子は目的・合意・任された範囲を確認し、必要なら依頼元Sessionと送信Turnから元の発言を読む。判断が足りない部分だけ保留し、独立した作業は進める。

## 実行条件の選定

- 作成・再選定時は `session.get_selection_policy` と宛先Provider・Workspaceの `session.get_catalog` を照合し、成果・不確実性・検証方法からModel・Depth・契約経路を選ぶ（Roleや短さでDepthを固定せず、既存SessionのProviderは変えない。OpenCodeは宛先catalogの完全model IDを使う）。
- 利用枠が判断を変えるときだけ `session.get_provider_quota` を確認し、古い値を利用可能・無料の根拠にしない。未合意のProvider・課金経路へ切り替えず、一度の指定で保存方針を変えない。
- 起動前に直接親が[専有Workspaceを準備](../architecture/subagent-workspace.md#子の作業領域と親の準備)する。通常子作成の権限は作成元の実行中TurnからWithMateが解決し（別Providerで同等の制限を保てなければ作成しない）、作成・通常送信に権限上書きを渡さない。Model・Roleの選択は操作許可ではない。

## 通常送信と実行中の補足

### 新しい依頼・報告（`session.enqueue`）

正確なSession・incarnationへ `session.enqueue` で送る。親→子ではModelとreasoningEffortを指定し（Depth非対応なら空文字列）、子→親は省略できる（受付時の親の保存設定を使用）。どちら向きでも権限は**受付時の宛先の保存Approval・Sandbox・Reviewer**であり、送信で保存設定や実行中Turnは変わらない。受付の実効設定は宛先catalogと照合する。

### 実行中の訂正・補足（`session.steer`）

直属親から通常のCodex子への、実行中Turnの訂正・補足だけに `session.steer` を使う。宛先の `session.get` が示すWithMateの `currentTurn.turnId` に固定し、ProviderのTurn IDは使わない。結果不明なら、そのTurnの保存入力を確認し別Turnや通常送信へ流さない。

### 受付エラー・応答喪失時の復旧

| 受付の証拠 | 送信元の次の動作 |
| --- | --- |
| Model・Depthが原因で未受付と確定 | 宛先catalogと[選定方針](#実行条件の選定)から今回のModel・Depthだけを選び直し、新しい `requestId` で再送する |
| 割当Workspaceの不在で未配送（`effect: none`） | [元の領域を復旧](../architecture/subagent-workspace.md#作業領域の再利用と回収)してから再送する |
| 応答喪失など受付結果が不明 | 再送せず、元の `requestId` と正確な宛先で `session.get_receipt` を照会する |
| 受付済み | 同じ依頼を重ねない。受入は作業結果で判断する |

## Coordinationによる相談と再開

判断を要する箇所だけ止め、回答を元の問いへ返す。

- **起票と配送**：調べても決まらなかった問い・根拠・保留範囲をCoordinationに保存し、`deliver: true` で**そのTurnの保存された実呼出元**へ届ける（起票済みなら同じIDでdeliver）。回答担当は担当内ならanswer、ユーザー判断が要るならescalateする。
- **多段委譲の例外**：全体統括A→個別統括B→Worker CでCの相談がBを起動した場合、Bの実呼出元はC。BがAの判断を要するなら、元の相談IDと論点を添えて直属親Aへ `enqueue` の `immediate` で送り、Aの返答をもとにBがCの相談へanswerする（Agent間照会をユーザー向けescalateで代用しない）。
- **ユーザーへの新規質問**：Coordinationのユーザー回答待ちとして起票する。利用不能・未実行と確定したときだけ、許されたProviderの質問機能または会話で問う（質問は操作承認の代わりにならない）。
- **再開と解消**：起票元は相談IDで回答を照合して保留箇所から再開し、使用時の操作と解消後のresolveを行う。自己解決ならwithdrawできる（有効な回答・受付済み配送・Turnは取り消されない）。

## 明示報告、Turn終了、親の受入

### 通常の最終報告

- 通常の子は依頼単位で1回、直接親へ `session.enqueue` で最終報告を送る。成果・根拠と、判断に響く失敗・未解決だけを、助詞を省かない自然な日本語で簡潔にまとめる。
- 最終応答や資料の保存だけでは親へ届かない。**親が送信元Turnの保存結果を参照する最終報告は `deliveryTiming: "after_source_turn"`** を使い、受付後は重ねて送らない（ユーザー応答・native子には不適用）。
- 配送後に独立作業がなければTurnを終え、待機を失敗とみてpolling・再送・重複委譲をしない。途中経過や工程終了だけの通知は送らず、報告前の連絡は資料変更の共有・Coordination相談・重大障害・親からの明示照会だけにする。

### 親の受入と中断時の復旧

- 親は報告と根拠を見て受入・修正依頼・統合を判断する。**受入時は「動いたか・テストが通ったか」だけでなく、「この差分・構造変更・追加テストは本当に必要か（もっと小さく直せないか）」を確認し、依頼にないエッジケースの防御仕様を後付けしない。** AI同士で仕様や修正版を何往復も膨らませず、差分が小さいうちに人間へ見せる。
- 子から親への作業ブランチのmergeも[merge先別のPR経路と承認条件](development.md#withmateでのmerge)に従い、親の受入をmerge承認にしない。
- 保存結果が必要なら依頼のreceiptIdまたは報告originの送信元Turnで `session.get_execution` と必要出力を読む（`completed` だけで受入にしない）。報告前の中断・失敗時は元の受付・保存結果から完了範囲と未確定を特定して修正・再開を決める。
