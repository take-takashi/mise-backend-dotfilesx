# mise-backend-dotfilesx

GitHub public repository 上の dotfiles を、mise の backend plugin として
tag version ごとに取得するための backend です。

## 使い方

```toml
[plugins]
dotfilesx = "https://github.com/take-takashi/mise-backend-dotfilesx"

[tools]
"dotfilesx:take-takashi/tmux-config" = "latest"
```

`dotfilesx:` の後ろには `owner/repo` 形式だけを指定します。plugin に別名を付けた場合は、その別名が prefix になります。

## スコープ

- GitHub public repository だけを対象にします。
- version 一覧では、`v1.2.3` と `1.2.3` のような安定版 SemVer tag だけを返します。
- 明示 version を指定した install では、SemVer ではない tag も GitHub archive として取得します。
- `.git` suffix、URL、SSH URL、サブディレクトリ指定、private repository、認証付き API は初期スコープ外です。
- dotfiles の copy、symlink、適用状態の管理、衝突解決は mise dotfiles 機能の責務です。

## 開発

```sh
mise run test:unit
mise run test:integration
mise run test
```

`test:unit` は GitHub にアクセスしません。`test:integration` は mise backend として plugin を link し、`mise.toml` の task env に設定した fixture 識別子を使って、GitHub API と archive download をローカル fixture で検証します。

## ADR

- [ADR 0001: Initial Backend Scope and Testing Strategy](docs/adr/0001-initial-backend-scope-and-testing.md)
