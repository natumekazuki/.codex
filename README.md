# Codex 個人設定（WithMate用）

`natumekazuki/.codex` は、WithMate で使う共通作業規約の正本と、Codex 固有の設定例・モデル指示・Hook を管理するリポジトリである。作業時の入口は [AGENTS.md](AGENTS.md)。Codex 単体 CLI・デスクトップアプリを作業環境には使わない。

## 構成

| 探したいもの | 場所 |
| --- | --- |
| 作業中の判断・条件付き参照 | [共通入口](AGENTS.md)、[用途別ガイド](docs/guides/) |
| 専門手順・実行時リマインド | [配布Skill](skills/)、[SessionStart hook](hooks.json)・[スクリプト](hooks/) |
| 設定例・組込み指示置換（任意） | [設定例](config.example.toml)、[WithMate用モデル指示（日本語）](.codex/model-instructions-withmate.ja.md)・[（英語）](.codex/model-instructions-withmate.md)、[取得版・訳](docs/system-prompt/) |
| 保守手順・記入例・履歴 | [保守runbook](docs/runbooks/)、[記入例](templates/)、[ADR](docs/adr/)、[リリースノート](docs/releases/README.md) |

## 管理先とリリース境界

他のプロジェクトでも参照する `AGENTS.md` や用途別ガイドには、共通の作業規約だけを記載する。本リポジトリ固有の保守手順は、この README または[保守runbook](docs/runbooks/) に置く。

- 課題・残件の管理先は [GitHub Issues](https://github.com/natumekazuki/.codex/issues)（外部書き込みは共通入口の承認範囲に従う）。統合先は `main`。
- `vMAJOR.MINOR.PATCH` タグが指すコミットを配布版とし、維持対象は各タグのリリースノートで明示した契約と配布 Skill 名・配置入口とする。破壊的な契約変更は major、互換な変更は minor／patch を上げ、[一覧](docs/releases/README.md) と版別ノートおよび GitHub Release を揃える。
- WithMate の変更を共通規約に反映するときは、前回の確認版から対象版まで、途中のプレビューも含めて変更点を照合する。確認した WithMate の版の範囲と反映内容を、本リポジトリの版別リリースノートに記録する。
- `.gitignore` は許可リスト方式とし、実設定（`config.toml`）・認証・履歴・DB・ローカル生成物は追跡しない。新規配布物を足すときは `.gitignore` で対象のみ許可し、`git check-ignore -v --no-index -- <path>` と `git ls-files -z | git check-ignore -z --no-index --stdin` で誤除外がないことを確認する。

### 版更新のマージ後

1. 版更新が `main` に入った実際の統合コミットの SHA を特定する。PR の作業ブランチ先端や確認時点の `main` の先端で代用せず、実際の統合差分をレビュー済みの全差分と照合し、対象の版・リリース一覧・版別ノートが揃っていることを確認する。PR と統合コミットの CI を確認し、チェックなしは成功と区別して記録する。
2. マージの承認とは別に、対象版のタグ作成・push・GitHub Release 公開のうち実行する操作について明示承認を確認する。ローカルと `origin` の同名タグ（注釈付きは参照先のコミットまで）、公開済みの Release のタグと本文、下書きの有無を確認する。承認がない場合や、不一致・CI 失敗・未確認・判断待ち・下書きがある場合は、該当する作業を保留して相談し、上書きや付け替え、下書きの公開は行わない。
3. 一致するタグや Release は再作成しない。`origin` にだけ一致するタグがあればローカルに取得し、両方になければ実際の統合 SHA に注釈付きタグを作成する。`origin` にない対象タグだけを通常の push で送り、`origin` のタグが実際の統合 SHA を指すことを確認する。その版の Release がなければ、タグ名をタイトル、版別ノートを本文にして GitHub Release を公開する。
4. 公開後はローカルと `origin` のタグの参照先、公開された版・本文・URL・Latest 表示の整合を再確認する。版・実際の統合 SHA・CI の結果・タグと公開の結果・URL・残件を報告する。

## プロバイダー共通の規約と固有の設定

Codex・Claude・OpenCode・Gemini で共通に使う作業規約・用途別ガイド・テンプレート・共通 Skill は、本リポジトリ（`.codex`）を正本とし、各プロバイダーで共通部分の内容を一致させる。入口ファイル名・ホームパス・設定形式・Skill frontmatter の自動起動制御キー・Hook・モデル指示などは、各プロバイダーの契約に合わせる。認証・実設定・WithMate が供給する一時接続情報・managed Skill は同期しない。

## WithMateでの配置と設定

配置先は OS ユーザーホーム直下の `~/.codex/`。WithMate の運用手順は `v10.0.0-preview.2` の契約を前提とする。

- `AGENTS.md`、`docs/guides/`、`templates/`、`skills/`、`hooks.json`、`hooks/` を同じ相対配置で揃える。
- `config.toml` には [config.example.toml](config.example.toml) から必要な項目を取り込み、`[features]` の `multi_agent = false` で Codex 内蔵サブエージェントを無効化する。モデル・Depth・Speed の選定は WithMate の `Selection Policy` と実カタログで行い、Session／Glossary MCP も WithMate が Turn ごとに供給する（URL や短命トークンを `config.toml` へ永続化しない）。
- 配布する Skill は [design-ui-information](skills/design-ui-information/)、[relaygraph](skills/relaygraph/)、[audit-codex-work-quality](skills/audit-codex-work-quality/)、および明示起動専用の [japanese-tech-writing-review](skills/japanese-tech-writing-review/)・[natural-japanese](skills/natural-japanese/)（同期は `pwsh ./scripts/sync-natural-japanese.ps1`、権利表示は [NOTICE](skills/natural-japanese/NOTICE)・[LICENSE](skills/natural-japanese/LICENSE)）。

## 検証と pre-commit

[`.githooks/pre-commit`](.githooks/pre-commit) と [CI](.github/workflows/ci.yml) は `python -B -X utf8 scripts/check-repo.py` および `./hooks/test-windows-launch.ps1` で差分検査（空白・競合マーカー・`scripts/check-repo.py` と `skills/audit-codex-work-quality/scripts/` 配下の Python で追加・変更した関数・クラスの docstring）、監査スクリプトの単体テスト、Windows hook の起動契約を検証する。手動確認は `python -B -X utf8 scripts/check-repo.py --staged`（または `--from main`、`--audit`）を使う。公開 CI にモデル実行や秘密情報は追加しない。
