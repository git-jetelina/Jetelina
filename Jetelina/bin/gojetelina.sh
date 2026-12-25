#!/usr/bin/env bash
set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

if [[ "$1" == "dev" || "$1" == "--revise" ]]; then
    echo "Starting Jetelina in DEV mode (with Revise)..."
    julia --project=. -i -e '
    using Pkg
    Pkg.instantiate()
    using Revise
    using Jetelina
    Jetelina.up()
    '
else
    echo "Starting Jetelina in NORMAL mode..."
    julia --project=. -e '
    using Pkg
    Pkg.instantiate()
    using Jetelina
    Jetelina.up()
    '
fi
