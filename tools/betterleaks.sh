#!/bin/sh
#####################################################################
# betterleaks 実行ラッパー
#####################################################################
set -eu

# 導入先が標準と異なる場合は環境変数で明示できる。
if [ -n "${BETTERLEAKS_BIN:-}" ]; then
    BIN="$BETTERLEAKS_BIN"
# ターミナルから実行した場合は PATH に載っている方を優先する。
elif command -v betterleaks >/dev/null 2>&1; then
    BIN=betterleaks
else
    # GUI 起動時は PATH が最小構成なので、よくあるインストール先を直接探す。
    BIN=""
    for candidate in \
        /opt/homebrew/bin/betterleaks \
        /usr/local/bin/betterleaks \
        "$HOME/.local/bin/betterleaks"
    do
        if [ -x "$candidate" ]; then
            BIN="$candidate"
            break
        fi
    done
fi

if [ -z "$BIN" ]; then
    echo "betterleaks が見つかりません。'./setup.sh'（または 'brew install betterleaks'）で導入してください" >&2
    exit 127
fi

# Why not v1 の --pre-commit --staged をそのまま渡すか: betterleaks v2 では
# これらのフラグが廃止されており、そのままでは起動に失敗するため。
# ステージ済み差分を一時ファイルに出してファイルを走査する形に変換する。
for arg in "$@"; do
    if [ "$arg" = "--pre-commit" ]; then
        tmpdir=$(mktemp -d)
        trap 'rm -rf "$tmpdir"' EXIT
        root=$(git rev-parse --show-toplevel)
        git -C "$root" diff --cached --no-color > "$tmpdir/staged.diff"
        "$BIN" --redact "$tmpdir/staged.diff"
        exit $?
    fi
done

exec "$BIN" "$@"
