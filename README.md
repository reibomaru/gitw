# gw - Git Worktree Manager

`gw` は git worktree の操作をシンプルにする zsh ツールです。`repo@branch` という命名規則で、ベースリポジトリの隣にワークツリーを作成・管理します。

## インストール

```zsh
# リポジトリをクローン
git clone https://github.com/yourname/gitw.git

# .zshrc に追加
source /path/to/gw.zsh
```

シェルの作業ディレクトリを変更するため、`source` で読み込む必要があります。

## 使い方

```
gw <command> [args]
```

### コマンド一覧

| コマンド | 説明 |
|---|---|
| `gw new [branch] [--from REF]` | 新しいワークツリーとブランチを作成。ブランチ名省略時は `wip-$RANDOM`、起点省略時はリモート HEAD |
| `gw get <branch>` | リモートブランチをワークツリーとしてチェックアウト |
| `gw go [branch]` | ワークツリーに移動。引数なしで fzf による対話選択。存在しなければ自動作成 |
| `gw home` | ベースワークツリーに戻る |
| `gw del [-f]` | 現在のワークツリーとブランチを削除 |
| `gw ls` | 全ワークツリーを一覧表示 |
| `gw gone` | マージ済み（リモートで削除済み）のブランチとワークツリーをまとめて削除 |
| `gw link <path>` | ベースワークツリーのファイル/ディレクトリをシンボリックリンク |
| `gw cc [branch]` | Claude Code を起動（オプションで指定ブランチのワークツリー内で） |

## 例

```zsh
# feature ブランチ用のワークツリーを作成して移動
gw new feature/login

# 現在のHEADから分岐して新しいブランチを作成
gw new hotfix/urgent --from HEAD

# リモートの既存ブランチをチェックアウト
gw get feature/api

# ワークツリーに移動（なければ自動作成）
gw go feature/login

# fzf でワークツリーを選択して移動
gw go

# ベースリポジトリに戻る
gw home

# 現在のワークツリーを削除
gw del

# ベースの .env をワークツリーにリンク
gw link .env

# マージ済みブランチを一括削除
gw gone
```

## ディレクトリ構造

```
~/projects/myapp/           # ベースリポジトリ (main)
~/projects/myapp@feature/   # gw new feature で作成
~/projects/myapp@hotfix/    # gw new hotfix で作成
```

## 依存

- **zsh** — シェルとして必須
- **git** — worktree 機能を使用
- **fzf** (オプション) — `gw go` の対話選択に使用

## 補完

zsh の補完が自動で有効になります。`gw` の後に Tab キーでサブコマンド、ブランチ名などが補完されます。

## ライセンス

MIT
