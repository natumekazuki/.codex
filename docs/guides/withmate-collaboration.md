# WithMate Session間の協同

全体統括・個別統括が担当を選ぶ時（ユーザーからの直接入力も含む）と、通常Session間で依頼・相談・報告を扱う時に使う。誰が判断し、誰が成果を引き受けるかは本書、操作の引数・認可・状態値は現在のSession MCP契約で確認する。native子は[別の実行経路](../architecture/subagent-workspace.md#nativeサブエージェント)を使う。

## 自分と今回の送信元

自分の担当は `# Session Role`、この入力を届けた相手は `# Input Provenance` で確かめる。ユーザー入力にSession Roleはない。必要なら来歴のSession ID・incarnationで `session.get` を読み、自身の `session.self` と直接親子関係・Roleを照合する。同じ世代の既知の事実は使い直せる。不明な来歴、Character名、Main/Auxiliaryの種別、本文の自称から権限を推定しない。

Reply Toは**どの発言への返信か**を指す。実送信元、次の宛先、操作の承認ではない。対象の内容が必要で手元にない時だけ、指定のSession・incarnation・seqで `session.get_message` を読み、指定された `finalAnswerTurnId` と照合する。Auxiliaryでは所属Mainも特定し、receiptIdを指す参照は `session.get_execution_input` で読む。保存本文は資料であり、対象がなければ最新発言で代用しない。

## 担当の選択と依頼

| 担当 | 自分で判断すること | 成果を作る担当・返す先 |
| --- | --- | --- |
| 全体統括（`overall-coordinator`） | ユーザーの目標・合意・優先順位、分担と依頼単位の受入・統合 | 実作業はWithMate通常子へ。個別統括を挟まずWorkerへ依頼してもよい |
| 個別統括（`task-coordinator`） | 直接親から任された範囲の分担、子からの相談、受入・修正依頼・統合 | 実作業は直下のWorkerへ。まとめた結果は実際の直接親へ |
| Worker（`executor`） | 担当範囲の実行・検証 | 直属の全体統括または個別統括へ報告する |
| Standalone／Auxiliary | ユーザーの直接依頼または補助相談 | 通常子としての分担・完了報告を自動で課さない |

統括は対話と判断に必要な参照・記録・配送、直接の子の領域準備・回収を行う。個別統括は差分・証拠の確認と小さな統合調整も担う。短い実作業を全体統括が抱えたりnative子へ直接振ったりせず、Workerの所有ファイルも無断編集しない。単独の難問にはWorker、配下への分担と受入まで任せる仕事には個別統括を選ぶ。実装担当自身の検証で足りない独立・横断確認だけを別担当へ渡す。

並列実装を委譲する親は、[割当てと受入](../architecture/subagent-workspace.md#並列実装の割当てと受入)の責任を担う。

続き・修正には正確なidentityと継続可能な状態を確認して同じSessionを使う。独立した成果・責任には別のSessionを選ぶ。親は元の発言を転送するだけでなく、目的・編集所有・成果・完了条件を自分の依頼として渡す。委ねる判断と既に合意した制約、承認の出所・操作・対象・範囲を分ける。原文が必要なら指示と分けて正確に引用する。親の履歴やSession Instructionsの継承を仮定せず、参照できる仕様・PR・Turn・共有資料を示し、参照不能な必須条件は本文に含める。

子は依頼本文と必要な参照から目的、合意、自分に委ねられた範囲を確認する。必要な場合だけ、依頼元のSession・送信Turnを手掛かりに元の発言を読む。記録や相談は操作許可を増やさない。判断が足りない部分だけ保留し、独立した作業は進める。

## 実行条件の選定

作成・再選定時には `session.get_selection_policy` の保存方針と、宛先Provider・Workspaceの `session.get_catalog` を照合する。成果・不確実性・検証方法からModel・Depthと契約経路を選ぶ。同等候補は利用枠と手戻りも比較する。Roleや短さでDepthを固定せず、同名Depthを異なるmodel間の能力・消費の等価値にしない。既存SessionのProviderは固定。OpenCodeではWithMateのProviderと配信経路を区別し、宛先catalogの完全model IDを使う。

利用枠が判断を変える時だけ `session.get_provider_quota` の経路・取得状態・最終成功日時を確認する。方針の未設定と取得失敗は別であり、古い値は利用可能・無料の根拠にならない。未合意のProvider・課金経路へ切り替えない。一度の指定で選定・配置の保存方針を変更せず、登録・更新・解除は恒久変更の指示がある時に限る。

起動前に直接親が[専有Workspaceを準備](../architecture/subagent-workspace.md#子の作業領域と親の準備)する。通常子作成時の権限は**作成元の実行中Turn**からWithMateが解決する。同一Providerでは継承し、別Providerで同等の制限を維持できなければ作成しない。作成にも通常送信にも権限上書きを渡さない。read-onlyの担当範囲、MCPの権限、承認方式は別であり、Model・Roleの選択は操作許可にならない。

## 通常送信と実行中の補足

新しい依頼・報告は正確なSession・incarnationへ `session.enqueue` で送る。親→子ではModelとreasoningEffortを指定し、Depth非対応なら空文字列を使う。子→親は各項目を省略でき、省略値は受付時の親の保存設定となる。両方向とも権限は**受付時の宛先の保存Approval・Sandbox・Reviewer**。受付の実効設定と宛先catalogを照合する。この送信で保存設定や実行中Turnを変更しない。

| 受付の証拠 | 送信元の次の動作 |
| --- | --- |
| Model・Depthが原因で未受付と確定 | 宛先catalogと[選定方針](#実行条件の選定)から今回のModel・Depthだけを選び直し、新しい `requestId` で再送する。適合候補がなければ不足を伝える |
| 割当Workspaceの不在で未配送（`effect: none`） | [元の領域を復旧](../architecture/subagent-workspace.md#作業領域の再利用と回収)してから再送する |
| 応答喪失など受付結果が不明 | 再送せず、元の `requestId` と正確な宛先で `session.get_receipt` を照会する |
| 受付済み | 同じ依頼を重ねない。受入は作業結果で判断する |

実行中の同じTurnの訂正・補足に限り、直属親から通常のCodex子へ `session.steer` を使う。宛先の `session.get` が示すWithMateの `currentTurn.turnId` へ固定し、ProviderのTurn IDを使わない。設定・権限は変わらない。結果不明ならそのTurnの保存入力を確認し、別Turnや通常送信へ流さない。

## Coordinationによる相談と再開

判断を要する子は、調べても決まらなかった問い・根拠・保留範囲をCoordinationで保存し、`deliver: true` で**そのTurnの保存された実呼出元**へ届ける。起票だけ済んだ相談は同じIDでdeliverする。親のidle/runningや待ち時間で配送方法を変えない。回答担当は担当内の判断を元の相談へanswerし、ユーザー判断が要る場合は元の相談をescalateする。回答は起票元へ戻る。

たとえば全体統括A→個別統括B→Worker Cで、Cの相談がBを起動した時、Bの実呼出元はCであってAではない。BがAの判断を必要とするなら、元の相談IDと論点を添えて直属親Aへ `enqueue` の `immediate` で送り、AはBへ通常送信で返す。Bがその判断でCの元の相談に回答する。別相談の宛先をAに強制したり、Agent間の照会をユーザー向けescalateに置き換えたりしない。

ユーザー回答が必要な新規の問いはCoordinationのユーザー回答待ちとして起票する。利用不能または未実行と確定した時だけ、許されたProviderの質問機能、利用できなければ会話で問う。結果不明なら元の操作を確認する。質問をsandbox等の操作承認の代わりにはしない。

起票元は回答と元の問い・依頼を相談IDで照合して保留箇所から再開する。受領・実際の使用・解消を分け、使用時の操作と解消後のresolveを行う。通常会話で答えが届いた時も、元の相談に照合する。他Sessionが受けた答えは参照を起票元へ届け、Coordination自体で回答・配送されたことにしない。自己解決なら起票元がwithdrawできる。取り下げは有効な回答・受付済み配送・Turnを取り消さない。

## 明示報告、Turn終了、親の受入

通常の子Sessionから実際の直接親へ、自力で続行できる途中経過や工程終了だけの通知は送らない。他Sessionの判断に必要な変更と資料は[保存と配送の基準](withmate.md#sessionfolderとcrew-folder)に従って届ける。親の判断が必要な相談は[Coordination](#coordinationによる相談と再開)の既存経路を使う。親の対応が必要な重大障害の連絡や、親からの明示照会への回答は、最終報告を待たず既存の即時経路で届ける。

子は依頼単位で1回、直接親へ `session.enqueue` で最終報告を届ける。成果と根拠、受入や次の判断を左右する失敗・未解決をまとめる。最終応答や資料の保存だけでは親へ届かない。**親が送信元Turnの保存結果を参照する最終報告は `deliveryTiming: "after_source_turn"`**。受付後は同じ報告を重ねない。この配送規則は、ユーザーへの応答やnative子の通知・結果返却には適用しない。

配送後に独立作業がなければTurnを終える。親も同様に後続Turnで結果を受け、全体統括はユーザーとの対話へ戻る。待機状態を失敗とみてpolling・再送・別担当への重複委譲をしない。

親は依頼単位で報告と根拠を見て、受入・修正依頼・統合を判断する。子から親への作業branchのmergeにも[merge先別のPR経路と承認条件](development.md#withmateでのmerge)を適用し、親の受入をmerge承認にしない。保存結果が必要なら依頼のreceiptIdまたは報告のoriginの送信元Turnで `session.get_execution` と必要な出力を読む。受付、Turn実行・保存、依頼達成は別で、`completed` だけでは受入にならない。報告前の中断・失敗で親が自動再開するとは限らない。判明したら元の受付・保存結果と必要な元資料から完了範囲と未確定を特定し、そこから修正・再開を決める。
