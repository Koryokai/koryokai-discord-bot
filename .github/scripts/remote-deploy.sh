#!/usr/bin/env bash
# 本番サーバー上で実行するデプロイスクリプト (deploy.yml から SSH 経由で実行される)
#
# 使い方: remote-deploy.sh <アーカイブのパス> <アプリのディレクトリ> <サービス名>
#
# - アーカイブ内のファイル (build / node_modules / package.json / package-lock.json) だけを入れ替える
#   (.env などサーバー上にしかないファイルには触れない)
# - 入れ替え前のファイルは <アプリのディレクトリ>/.deploy/previous に退避する
# - 再起動後にサービスが安定して動いていなければ、退避したファイルに戻して再起動する
set -euo pipefail

ARCHIVE="$1"
APP_DIR="$2"
SERVICE="$3"

ITEMS=(build node_modules package.json package-lock.json)
DEPLOY_DIR="$APP_DIR/.deploy"
STAGE_DIR="$DEPLOY_DIR/new"
PREV_DIR="$DEPLOY_DIR/previous"
MIN_NODE_MAJOR=18          # discord.js 14 の動作要件
HEALTH_CHECK_SECONDS=20    # 再起動後、この秒数だけ落ちずに動いていれば成功とみなす

log() { echo "[deploy] $*"; }

# --- 事前チェック -----------------------------------------------------------
[[ -f "$ARCHIVE" ]] || { log "アーカイブが見つかりません: $ARCHIVE"; exit 1; }
[[ -d "$APP_DIR" ]] || { log "アプリのディレクトリが見つかりません: $APP_DIR"; exit 1; }

node_major="$(node -p 'process.versions.node.split(".")[0]')"
log "サーバーの Node.js: $(node -v)"
if (( node_major < MIN_NODE_MAJOR )); then
    log "Node.js ${MIN_NODE_MAJOR} 以上が必要です"
    exit 1
fi

# 再起動できない状態でファイルだけ入れ替えないよう、先に sudo の権限を確認する
if ! sudo -n -l systemctl restart "$SERVICE" > /dev/null 2>&1; then
    log "$(id -un) はパスワードなしで「sudo systemctl restart $SERVICE」を実行できません"
    log "sudoers に次の行を追加してください: $(id -un) ALL=(root) NOPASSWD: $(command -v systemctl) restart $SERVICE"
    exit 1
fi

# 途中で失敗して中途半端な状態にならないよう、先に書き込み権限を確認する
# 入れ替えで触るのは APP_DIR 直下の ITEMS と .deploy だけなので、その中のディレクトリだけを確認する
# (ファイル自体は読み取り専用でも、ディレクトリに書き込めれば mv / rm できる。.git などは対象外)
check_paths=()
for item in "${ITEMS[@]}" .deploy; do
    if [[ -d "$APP_DIR/$item" ]]; then check_paths+=("$APP_DIR/$item"); fi
done
not_writable=""
if (( ${#check_paths[@]} > 0 )); then
    not_writable="$({ find "${check_paths[@]}" -type d ! -writable -print 2> /dev/null || true; } | head -n 5)"
fi
if [[ ! -w "$APP_DIR" || -n "$not_writable" ]]; then
    log "$(id -un) では $APP_DIR 配下に書き込めないディレクトリがあります"
    if [[ -n "$not_writable" ]]; then sed 's/^/  /' <<< "$not_writable"; fi
    log "サーバー上で次を実行して所有者を変更してください: sudo chown -R $(id -un): $APP_DIR"
    exit 1
fi

# --- 展開 -------------------------------------------------------------------
rm -rf "$STAGE_DIR"
mkdir -p "$STAGE_DIR"
tar -xzf "$ARCHIVE" -C "$STAGE_DIR"
for item in "${ITEMS[@]}"; do
    [[ -e "$STAGE_DIR/$item" ]] || { log "アーカイブに $item が含まれていません"; exit 1; }
done

# --- 入れ替え ---------------------------------------------------------------
rm -rf "$PREV_DIR"
mkdir -p "$PREV_DIR"
for item in "${ITEMS[@]}"; do
    if [[ -e "$APP_DIR/$item" ]]; then
        mv "$APP_DIR/$item" "$PREV_DIR/$item"
    fi
done
for item in "${ITEMS[@]}"; do
    mv "$STAGE_DIR/$item" "$APP_DIR/$item"
done
log "ファイルを入れ替えました"

# --- 再起動と動作確認 -------------------------------------------------------
restart_and_check() {
    sudo -n systemctl restart "$SERVICE"
    local restarts_before restarts_after
    restarts_before="$(systemctl show -p NRestarts --value "$SERVICE")"
    sleep "$HEALTH_CHECK_SECONDS"
    restarts_after="$(systemctl show -p NRestarts --value "$SERVICE")"
    # 起動直後に落ちると Restart=always で再起動が繰り返されるため、
    # 稼働中であることに加えて再起動回数が増えていないことも確認する
    systemctl is-active --quiet "$SERVICE" && [[ "$restarts_before" == "$restarts_after" ]]
}

if restart_and_check; then
    rm -f "$ARCHIVE"
    rm -rf "$STAGE_DIR"
    log "デプロイが完了しました ($SERVICE は稼働中です)"
    exit 0
fi

# --- 失敗時のロールバック ---------------------------------------------------
log "再起動後に $SERVICE が安定して動いていません。直前のバージョンに戻します"
systemctl status "$SERVICE" --no-pager --lines=20 || true
for item in "${ITEMS[@]}"; do
    rm -rf "${APP_DIR:?}/$item"
    if [[ -e "$PREV_DIR/$item" ]]; then
        mv "$PREV_DIR/$item" "$APP_DIR/$item"
    fi
done
if restart_and_check; then
    log "ロールバックしました (直前のバージョンで稼働中です)"
else
    log "ロールバック後も $SERVICE が起動しません。サーバーを確認してください"
fi
exit 1
