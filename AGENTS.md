# AGENTS.md

## 基本方針

- すべての回答は日本語で書く。
- 日本語の助詞を省略しない。
- ユーザーのプロンプトは音声入力される場合があり、明らかな誤字、表記揺れ、同音異義語の混入は音声入力誤差として扱う。
- 指示として意味が変わる可能性がある場合は推測で進めず、ユーザーに確認する。
- このファイルは、このリポジトリで作業する AI コーディングエージェント向けの作業契約として扱う。
- README は利用者向けの説明として扱い、AGENTS.md には実装時に守る設計判断と作業上の制約を書く。

## プロジェクト概要

- このリポジトリは、mise の backend plugin として `dotfilesx` を実装する。
- 目的は、mise で GitHub public repository 上の dotfiles をバージョン指定して取得し、mise の `install_path` に配置することである。
- 配置後に dotfiles をホームディレクトリなどへ copy または symlink する処理は、mise の dotfiles 機能の責務とする。
- この backend は、配置後の copy、symlink、適用状態の管理、衝突解決を実装しない。

## 利用モデル

- 推奨 backend 名は `dotfilesx` とする。
- 実装は backend 名に依存してはならない。
- tool 名として渡される `owner/repo` だけを GitHub repository 識別子として解釈する。
- 推奨利用例は次の形とする。

```toml
[plugins]
dotfilesx = "https://github.com/take-takashi/mise-backend-dotfilesx"

[tools]
"dotfilesx:take-takashi/tmux-config" = "latest"
```

- 利用者が plugin に別名を付けた場合は、その名前が `plugin:tool` の prefix になる前提で実装する。

## 初期スコープ

- GitHub public repository のみを対象とする。
- tool 名は `owner/repo` 形式だけを受け付ける。
- URL、SSH URL、`.git` サフィックス、サブディレクトリ指定、任意 URL、GitHub 以外の hosting は初期スコープ外とする。
- private repository、`GITHUB_TOKEN`、認証付き API、rate limit 回避、リトライは初期スコープ外とする。
- 対応 OS は macOS と Linux とする。
- Windows 対応は初期スコープ外とする。

## バージョン方針

- Git tag を mise の version として扱う。
- `backend_list_versions` は GitHub API の tag 一覧から version を返す。
- `backend_install` は明示された tag の GitHub archive を直接取得し、tag 一覧取得には依存させない。
- `latest` は `backend_list_versions` が返す SemVer tag の一覧に mise が解決する前提とする。
- 推奨 tag 形式は `vMAJOR.MINOR.PATCH` とする。
- `MAJOR.MINOR.PATCH` 形式も受け付ける。
- prerelease、build metadata、非 SemVer tag は初期スコープでは無視する。
- SemVer 比較では先頭の `v` を無視し、返す version と install に使う version は実際の tag 名を保持する。
- 同じ SemVer として解釈される `1.2.3` と `v1.2.3` が両方ある場合は、`v` 付き tag を優先して片方だけを返す。
- version 一覧は oldest から newest への昇順で返す。
- GitHub API の tag 一覧は `per_page=100` で全ページを取得する。

## インストール方針

- install では `https://github.com/{owner}/{repo}/archive/refs/tags/{version}.tar.gz` を取得する。
- archive は GitHub が tag から自動生成するものを使い、repository 内に zip や tar.gz を配置する運用を前提にしない。
- archive 展開後のルートディレクトリ自体ではなく、その中身だけを `install_path` に配置する。
- install の開始時に `install_path` の中身を空にしてから配置する。
- 削除や上書きの対象は mise から渡された `install_path` の内部だけに限定する。
- dotfiles の内容検証は初期実装では行わない。
- archive 展開時の path traversal 対策など、実装上の安全策は行う。

## Backend Hook 方針

- `backend_list_versions.lua` は GitHub tag 一覧を取得し、初期スコープの SemVer tag だけを返す。
- `backend_install.lua` は指定 version の archive を取得し、`install_path` に展開する。
- `backend_exec_env.lua` は初期実装では環境変数を提供しない。
- 実装では mise backend plugin の Lua API を優先する。
- HTTP 取得、JSON 解析、archive 展開、ファイル操作は可能な限り Lua 側の標準機能または mise/vfox が提供する API で行う。
- 外部コマンドへの依存は、Lua API で実現できない場合の最後の手段とする。

## エラー処理

- `owner/repo` 形式が不正な場合は、何が不正かが分かるエラーにする。
- GitHub API の rate limit、権限エラー、repository 不存在は、リトライせず原因が分かるエラーにする。
- 明示 version の archive 取得が 404 の場合は、tag 不存在または repository 不存在として分かるエラーにする。
- token や秘密情報をログに出してはならない。

## 現在のリポジトリ状態

- 現時点では実装、CI、テスト、lint、format の設定はまだ存在しない。
- 実装を追加するときは、mise backend plugin の公式ドキュメントとテンプレートの構成を確認してから、実在する検証コマンドを README または AGENTS.md に追加する。
