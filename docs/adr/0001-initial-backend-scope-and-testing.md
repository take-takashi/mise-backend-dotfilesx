# ADR 0001: 初期 backend スコープとテスト方針

## ステータス

採用

## 背景

このリポジトリは、`dotfilesx` という名前の mise backend plugin を実装します。
この backend は、GitHub public repository の tag archive から dotfiles を取得し、mise が渡す `install_path` に配置します。

この backend は、ユーザーのホームディレクトリへの copy、symlink、適用、衝突解決を扱いません。それらの責務は mise dotfiles 機能に残します。

## 決定

- tool 名として `owner/repo` 形式だけを受け付けます。
- GitHub URL、SSH URL、`.git` suffix、サブディレクトリ指定、private repository、認証、GitHub 以外の hosting は初期スコープ外にします。
- `backend_list_versions` は、`vMAJOR.MINOR.PATCH` と `MAJOR.MINOR.PATCH` 形式の安定版 SemVer tag だけを返します。
- `backend_list_versions` は、prerelease tag、build metadata tag、非 SemVer tag を無視します。
- `backend_install` は SemVer を必須にしません。明示指定された tag を、そのまま GitHub tag archive URL として使って install します。
- `backend_install` でも、未対応文字や危険な文字を含む version 文字列は拒否します。
- `v1.2.3` と `1.2.3` が両方ある場合、`backend_list_versions` は `v` 付き tag だけを返します。
- `backend_list_versions` は SemVer 昇順で version を返します。
- GitHub tag API の pagination は `per_page=100` を使い、空配列が返るまで `page` を増やします。
- GitHub API と archive HTTP エラーは、初期実装では retry しません。
- `backend_exec_env` は環境変数を提供しません。
- install では、まず archive を一時ディレクトリに展開します。
- GitHub archive には root directory が 1 つだけ含まれる前提にし、その root directory の中身だけを `install_path` にコピーします。
- `install_path` 自体は削除しません。新しい内容をコピーする前に、`install_path` の中身だけを削除します。
- 隠しファイルもコピー対象にします。
- HTTP、JSON、archive、ファイル操作では、Lua、mise、vfox の API を優先します。
- それらの API で実現できない場合は、fallback として `curl`、`tar`、`rm`、`cp`、`find` などの外部コマンドを使ってよいことにします。
- fallback コマンドが存在しない場合は、分かりやすいエラーにします。
- shell 展開への依存は避けます。コマンド実行が必要な場合は、可能な限り引数として安全に渡します。文字列 command しか使えない場合は、入力値を明示的に quote します。
- Unit Test と Integration Test を分けます。
- Unit Test は純粋な Lua logic を対象にし、GitHub へアクセスしません。
- Integration Test は mise task 経由で backend を実行します。
- Integration Test は task に設定した fixture 識別子を使い、GitHub API と archive download をローカル fixture で mock できます。これにより、未認証 GitHub API の rate limit を避けます。

## 影響

- `latest` は、安定版 SemVer tag だけから解決されます。
- ユーザーは、明示指定すれば非 SemVer tag も install できます。
- 初期スコープの実装を小さく保ちながら、path traversal、未対応入力、`install_path` cleanup まわりの安全性を確保できます。
- デフォルトの Integration Test は、mise とローカル fixture 生成に依存します。
- 実際の GitHub network behavior を検証する必要が出た場合は、別途 live GitHub end-to-end test を追加できます。
