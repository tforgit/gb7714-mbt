#!/bin/sh
# No network access. Prefer a bundled CLI when running from an extracted archive.
set -eu
cd "$(dirname "$0")/.."
if [ -f bin/gb7714.cjs ]; then
  cli=bin/gb7714.cjs
else
  if [ -x .tools/moon/bin/moon ]; then
    export MOON_HOME="$PWD/.tools/moon"
    export PATH="$MOON_HOME/bin:$PATH"
  fi
  moon build --release
  cli=_build/js/release/build/cmd/gb7714/gb7714.js
fi
out=$(mktemp)
trap 'rm -f "$out"' EXIT
for style in numeric author-year; do
  printf '\n%s\n' "$style"
  for ext in bib json; do
    node "$cli" "examples/verified.$ext" --style "$style" --strict > "$out"
    diff -u "examples/verified-$style.txt" "$out"
  done
  cat "$out"
done
printf '\n两种输入、两种体制均与手写期望一致。\n'

printf '\n按首次引用顺序，从 BibTeX 和 CSL-JSON 中选取三条文献\n'
node "$cli" examples/conference.bib examples/chapters.json --order examples/order.txt --strict > "$out"
diff -u examples/ordered.txt "$out"
cat "$out"
