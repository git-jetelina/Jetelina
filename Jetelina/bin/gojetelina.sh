#!/usr/bin/env bash
set -e

# スクリプトのある bin/ ディレクトリの1つ上（プロジェクトルート）へ移動
PROJECT_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$PROJECT_ROOT" || exit 1

# 二重起動防止（stopjetelina.sh と同じ条件で既存プロセスをチェック）
if pgrep -f "Jetelina.up" > /dev/null 2>&1; then
    echo "Jetelina is already running (PID: $(pgrep -f 'Jetelina.up' | tr '\n' ' '))."
    exit 1
fi

if [[ "$1" == "dev" || "$1" == "--revise" ]]; then
    echo "Starting Jetelina in DEV mode (foreground with Revise)..."
    julia --project=. -i -e '
    using Pkg
    Pkg.instantiate()
    using Revise
    using Jetelina
    for (root, dirs, files) in walkdir("src")
        for f in files
            endswith(f, ".jl") && Revise.track(Jetelina, joinpath(root, f))
        end
    end
    @async Jetelina.up()
    '
else
    LOG_FILE="$PROJECT_ROOT/data/logs/jetelina_stdout.log"
    mkdir -p "$(dirname "$LOG_FILE")"

    echo "Starting Jetelina in NORMAL mode (background)..."
    nohup julia --project=. -e '
    using Pkg
    Pkg.instantiate()
    using Jetelina
    Jetelina.up()
    ' > "$LOG_FILE" 2>&1 &

    echo "Jetelina started in background (PID: $!)."
    echo "Console log: $LOG_FILE"
fi
