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

## mise dotfiles と連携する

この backend は、repository の中身を mise が管理する `install_path` に配置します。ホームディレクトリへの symlink は作りません。インストール先は `mise where` で確認できます。

```sh
mise where "dotfilesx:take-takashi/nvim-config@latest"
```

mise は install directory 配下に version alias symlink を作ります。`v` prefix tag を `latest` でインストールした場合は、次のように `vlatest` が作られることがあります。

```text
~/.local/share/mise/installs/dotfilesx-take-takashi-nvim-config/
  v0      -> ./v0.0.1
  v0.0    -> ./v0.0.1
  v0.0.1/
  vlatest -> ./v0.0.1
```

`latest` 追従で mise dotfiles の source にしたい場合は、この alias symlink を指定します。

```toml
[tools]
"dotfilesx:take-takashi/nvim-config" = "latest"

[dotfiles]
"~/.config/nvim" = "~/.local/share/mise/installs/dotfilesx-take-takashi-nvim-config/vlatest"
```

major や minor に固定したい場合は、mise が作る prefix alias を指定します。

```toml
[tools]
"dotfilesx:take-takashi/nvim-config" = "v0"

[dotfiles]
"~/.config/nvim" = "~/.local/share/mise/installs/dotfilesx-take-takashi-nvim-config/v0"
```

設定後に dotfiles を適用します。

```sh
mise dotfiles apply
mise dotfiles status
```

`current` のような固定名は、この backend では作りません。`install_path` の外側に独自の state を持たず、mise が作る install alias symlink を使う方針です。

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
