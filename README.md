# 光陵会Discord bot

![Node.js](https://img.shields.io/badge/-Node.js-339933.svg?logo=node.js&style=popout)
![Discord.js](https://img.shields.io/badge/-Discord-7289DA.svg?logo=discord&style=popout)
![TypeScript](https://img.shields.io/badge/-TypeScript-44BDFF.svg?logo=typescript&style=popout)
![ESLint](https://img.shields.io/badge/-ESLint-4B32C3.svg?logo=eslint&style=popout)

## 概要

光陵会のDiscordサーバーで使用しているbotです。  
以下の機能があります。  

- スラッシュコマンド setup : 初期設定を促すメッセージを表示します
- 初期設定モーダル : 入力者にサーバーニックネームとロールを付与します

## 使用技術

- Node.js v26.15.1
- TypeScript 6.0.x
- Discord.js 14.x
- dotenv
- ESLint 10.x

## 環境構築手順

[Volta](https://volta.sh/) (Nodeバージョン管理ツール) をインストールする

```bash
# install Volta
$ curl https://get.volta.sh | bash
```

リポジトリのクローン

```bash
# Gitクローン
$ git clone git@github.com:Koryokai/koryokai-discord-bot.git
```

Nodeパッケージをインストールする

```bash
# プロジェクトルートに移動
$ cd [プロジェクトルート]

# npmインストール
$ npm install
```

プロジェクトルートに`.env`ファイルを作成する  
(.envファイルの内容は管理者に問い合わせてください)

```bash
# .envの作成
$ touch .env
```

botサーバを起動する

```bash
# TypeScriptのままテストする場合
$ npm run test

# JavaScriptビルド
$ npm run compile

# ビルドファイルの実行
$ npm run start
```

## 開発手順

1. mainブランチから、`feature/[xxx]`の形式で開発ブランチを切る
2. ファイルに変更を加える
3. リモートに開発ブランチをプッシュする
4. mainブランチに向けてPRを作成し、レビュアーを @t-a-yokohama / アサインを自分に設定する
5. @t-a-yokohama がマージするのを待つ(自分でマージしない)

## デプロイ

GitHub の Actions タブで「Deploy」ワークフローを選び、「Run workflow」から手動で実行します ([deploy.yml](.github/workflows/deploy.yml))。  
実行時に選んだブランチの内容がデプロイされます。サーバーへは Cloudflare Tunnel 経由で SSH 接続します。

1. GitHub Actions 上でトランスパイルし、`build` と本番用の `node_modules` を tar.gz にまとめる
2. SFTP でサーバーのSSHユーザーのホームディレクトリへアップロードする
3. SSH で [remote-deploy.sh](.github/scripts/remote-deploy.sh) を実行し、`/opt/KoryokaiBot` のファイルを入れ替えて `koryokaibotd` を再起動する
4. 再起動後20秒間サービスが落ちずに動いていれば成功、落ちた場合は直前のバージョンに自動で戻す

サーバー上の `.env` は入れ替えの対象外です。直前のバージョンは `/opt/KoryokaiBot/.deploy/previous` に残ります。

### 初回のみ必要な準備

デプロイ用のSSH鍵を作成し、公開鍵をサーバーのデプロイユーザーの `~/.ssh/authorized_keys` に登録する

```bash
ssh-keygen -t ed25519 -N "" -C "koryokaibot-deploy" -f ./koryokaibot-deploy
```

デプロイユーザーが `/opt/KoryokaiBot` に書き込めるようにする (サーバー上で実行)

```bash
sudo chown -R [デプロイユーザー] /opt/KoryokaiBot
```

デプロイユーザーがパスワードなしでサービスを再起動できるようにする (サーバー上で `sudo visudo -f /etc/sudoers.d/koryokaibot` を実行し、以下を記述)

```text
[デプロイユーザー] ALL=(root) NOPASSWD: /usr/bin/systemctl restart koryokaibotd
```

GitHub リポジトリの Settings → Environments に `production` を作成し、以下の Secrets を登録する

| Secret | 必須 | 内容 |
| --- | --- | --- |
| `SSH_HOST` | ✅ | Cloudflare Tunnel で公開している SSH のホスト名 |
| `SSH_USER` | ✅ | デプロイユーザー名 |
| `SSH_PRIVATE_KEY` | ✅ | 上で作成した秘密鍵 (`koryokaibot-deploy`) の中身 |
| `SSH_KNOWN_HOSTS` | ✅ | `[ホスト名] [鍵の種類] [公開鍵]` の形式のサーバーのホスト鍵 (サーバーのなりすまし対策)。サーバー上の `/etc/ssh/ssh_host_ed25519_key.pub` の先頭にホスト名を付けたもの |
| `CF_ACCESS_CLIENT_ID` | | Cloudflare Access でホスト名を保護している場合のみ。サービストークンの Client ID |
| `CF_ACCESS_CLIENT_SECRET` | | 同上。サービストークンの Client Secret |
