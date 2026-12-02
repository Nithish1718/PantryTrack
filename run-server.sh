#!/usr/bin/env bash
set -euo pipefail

project_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
if ! command -v python3 >/dev/null || ! python3 -c 'import sys; sys.exit(sys.version_info < (3, 9))'; then
    echo "Larder requires Python 3.9 or newer." >&2
    exit 1
fi

cd "$project_dir/Backend"
exec python3 server.py "$@"
