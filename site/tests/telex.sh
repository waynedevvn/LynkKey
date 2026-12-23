#!/bin/zsh
# Checks the Telex of the web page against the engine of the app.
# Side effects: builds
# Usage: site/tests/telex.sh
# Exit status: 0 the same on every word; 1 a difference.
set -euo pipefail
here=${0:A:h}
swift build -q -c release --package-path "$here/engine"
exec node "$here/compare.mjs" "$here/engine/.build/release/engine"
