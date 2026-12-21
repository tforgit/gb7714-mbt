#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
if [ -x .tools/moon/bin/moon ]; then
  export MOON_HOME="$PWD/.tools/moon"
  export PATH="$MOON_HOME/bin:$PATH"
fi
moon fmt --check
moon check --deny-warn
moon test
moon test --release
moon test . --target wasm-gc
moon build --release
node scripts/verify.mjs
