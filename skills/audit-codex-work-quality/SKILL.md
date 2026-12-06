---
name: audit-codex-work-quality
description: 日次・夜間など、期間を指定したCodex作業監査を明示的に頼まれたときに使う。実際の成果と検証から、品質やレビューが収束した理由を調べ、観点ごとにSQLiteの履歴へ記録する。通常のコードレビュー、単一作業の検証報告や引継ぎには使わない。
---

# Codex Work Quality Audit

依頼者が、何がうまくいき、どの判断で手戻りが起きたかを成果物から確かめられるようにする。一つの目的に向かう変更を単位に、最終成果物、維持する契約、実施した検証、期間内の出来事から答える。Session数、行数、作業時間を品質の点数にしない。usage・token・rate limitは明示依頼があるときだけ別に扱う。実行元のProviderにかかわらず、監査対象はCodexのセッション記録とWithMate DBである。

## 対象と履歴を先に決める

依頼者と同じ区間を見て、過去に答えた同じ問いを重ねて調べない。

- 開始・終了を一度だけ、オフセットなしの絶対ローカル日時にする。一つのtimezoneの半開区間 `[start, end)`（開始を含み、終了を含まない）と、対応するUTCを示す。
- 時刻の不足が結論を変えるときだけ確認する。暗黙に暦日や複数区間に広げない。
- `end > start` とし、未来の開始、DSTで曖昧・存在しない時刻は受け付けない。既定の `Asia/Tokyo` 以外のIANA timezoneにはhostのtimezone dataが必要。
- 収集時点が終了前なら `partial`、終了後なら `complete` として扱う。
- [監査履歴の契約](references/audit-history.md)に従い、UTC区間、workspace scope、`focus_key`、具体的な `focus_question`、契約versionでlookupし、観点ごとにclaimする。同義に見える問いを勝手にまとめない。
- `reuse` なら完了済み結果を使い、`busy` なら重複着手しない。`claimed` の観点だけを収集・分析し、長い作業ではheartbeatする。
- 強制の再実行は、再分析を明示された場合に限る。

## 収集範囲と読取境界

証拠が必要な範囲だけを読み、依頼者の元データや作業を変えない。

- SQLite CLI（`sqlite3 --version`）、対象のWithMate DB、Codexのsessionsを確認する。欠けていれば別実装に切り替えず、開始済みclaimを `fail` で閉じる。
- WithMate DBの同一接続で `sqlite3 -readonly` と `PRAGMA query_only=ON` を使う。Memory tableは読まない。
- rolloutは読み取り専用でstream処理する。リポジトリ・GitHubも読み取り専用とする。
- 監査結果を書き込む先は専用の履歴DBだけ。規約・PR・設定は変更しない。

Skillの `scripts/collect_session_evidence.py` で、まずSession indexを取得する。例えばSkill directoryから:

```powershell
python scripts/collect_session_evidence.py --start 2026-08-01T20:00 --end 2026-08-02T04:00 --timezone Asia/Tokyo
```

- **区間・所属。** Session作成日ではなくevent時刻を使う。rolloutのpath日付は探索の手掛かりであり、mtimeで代用しない。末尾が区間より前と確かめられないfileは候補に残す。WithMateの時刻域は抽出前に調べ、不正値やrolloutの解釈不能時刻を理由別件数で `data_gaps` に含める。`--workspace` 指定時は統合前に大小文字を区別しないexact pathで絞る。未指定なら全所属を `workspaces` に示す。
- **同一event。** user本文はCharacter envelopeの構造だけを除き空白・改行を保つ。sourceをまたぐmessageはkind・本文digest・正確なUTC時刻が一致し、各sourceで一意の場合だけ統合する。tool callとresultの対応は同じcanonical session・source内の非空の文字列call IDが双方で一意の場合に限る。
- **indexとdetail。** indexは時刻、workspace、source、event種別・失敗件数、先頭・末尾からの短いgoal/outcome cueと省略量を示す。events、command/output、raw error、stderr、provider・audit payloadの本文は出さない。問いや失敗の根拠を深掘りするSessionだけ `--detail --session-id <id>` で選ぶ。detailは制限内の本文・元の長さ・truncation・SHA-256・source・操作・対応識別子・構造化された成否を含む。非文字列payloadの変換失敗もgapとし、reasoning・usage・provider payload全体は出さない。
- **結果不明と上限。** 明示error・turn/provider error・構造化されたtool失敗をknown failureとして優先し、それだけでdetail出力上限を超えたら停止する。構造化されていない成否やresultの欠落・曖昧な対応はunknownであり、件数とdetailの `unknown_failure_status_events`・`unknown_failure_status_omitted` を区別する。collectorのbyte・行・file・event等の資源上限超過は失敗であり部分成功ではない。SQLite byte上限はschema確認を含む全queryのstdout合計。`--max-events-per-session` と `--max-events` はdetail専用の正の値で、indexのcue上限とは別である。

入出力pathや上限を指定する場合はcollectorの `--help` を使う。収集の欠落・省略・不正行は結論の根拠に反映する。raw log・抽出JSONの保存やstdoutのfile出力は既定で行わず、保存の明示依頼を要する。公開PRもraw diff・review本文を中間fileや報告へ複製しない。

## 論理変更を検証する

最終成果に対して、区間内のどの証拠が問いに答えるかを確かめる。

- [品質rubric](references/quality-rubric.md)で、観測した成果、変更規模が目的に見合うか、実際に起き得る異常系、指摘の妥当性を評価する。
- 関連PRを結び付ける手掛かりは、Session内で明示されたURL・番号、同じリポジトリの正確なcommit OID、一意なhead branchに限る。
- PRのリポジトリ・base/head・commitを読み戻し、対応の根拠と確信度を残す。時刻や話題が似ているだけでは結び付けない。
- 認証済みの読み取り専用の照会を使い、最終差分・レビュー・チェック・mergeなどを必要な範囲で見る。取得や対応付けができなければ、残りの監査を進める。
- PRを作らない成果を、それだけで未完了にしない。
- 区間内のeventだけを観測として数える。区間外で原因をたどった資料は `causal context`、終了後のmerge・CI・revertなどは `outcome context` として分ける。
- 後から得た情報で、当時の規約違反や事前に発見できたはずの欠落を作らない。
- 結果に響く指摘は、同じ不変条件・失敗の種類ごとにまとめる。実際に見つかった時点と、当時の根拠で見つけられた地点を分ける。
- rubricに従い、競合仮説・反証・既存の防止策・成功例との差を比較する。改善案や実験は依頼された場合に限り、根拠のある因果関係に結び付ける。

## 結果の確定

次回の監査で再利用する記録と、今回の依頼者に返す説明を分ける。

### 履歴DBに残す

- 最終報告前に、観点ごとの短い利用者向け要約を[履歴契約](references/audit-history.md)の項目と上限に従って `complete` する。完了できなかったclaimは `fail` で閉じる。
- 許可済みfieldにも、生の記録、commandや出力、エラー、PR・レビュー本文、絶対workspace pathを入れない。CLIの型・件数・長さの検査では、自由文の機密や転載は見つけられない。

### 人に報告する

- 固定区間と問いへの結論から書き、どの成果物や検証が根拠かを普通の日本語で示す（電報調や漢語圧縮を避ける）。確信度を変える不足は、どの結論に影響するかを伝える。
- 履歴の入力項目を報告の空欄にしない。書き分けの例は[監査結果の伝え方](references/quality-rubric.md#8-監査結果の伝え方)を参照する。
- 保存に失敗した場合は、分析結果と履歴に記録できなかったことを分けて伝える。次回、履歴からの再利用や重複防止ができないことも示す。
