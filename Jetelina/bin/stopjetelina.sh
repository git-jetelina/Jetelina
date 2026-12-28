#!/usr/bin/env bash
set -e

PORT="${1:-8000}"

# スクリプトのある bin/ ディレクトリの1つ上（プロジェクトルート）へ移動
PROJECT_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$PROJECT_ROOT" || exit 1

# 1. Jetelina.up() を実行している Julia プロセスを検出して SIGINT (Ctrl+C 相当) を送信
PIDS=$(pgrep -f "Jetelina.up" || true)

if [ -n "$PIDS" ]; then
    echo "Stopping Jetelina (PID: $PIDS)..."
    kill -INT $PIDS
    sleep 1
    echo "Jetelina stopped."
else
    # 2. 見つからない場合はポート番号（デフォルト 8000）を占有しているプロセスを確認
    PORT_PID=$(lsof -ti :"$PORT" 2>/dev/null || true)
    if [ -n "$PORT_PID" ]; then
        echo "Stopping process on port $PORT (PID: $PORT_PID)..."
        kill -INT $PORT_PID
        sleep 1
        echo "Process on port $PORT stopped."
    else
        echo "Jetelina is not running."
    fi
fi
