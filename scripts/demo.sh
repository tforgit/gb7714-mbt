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
demo=$(mktemp -d)
out="$demo/output"
trap 'rm -rf "$demo"' EXIT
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

printf '\n同一篇论文，先按 2015 版再按 2025 版显示姓氏\n'
for standard in 2015 2025; do
  node "$cli" examples/verified.bib --standard "$standard" --strict > "$out"
  printf '%s  ' "$standard"
  head -n 1 "$out"
done
for style in numeric author-year; do
  for ext in bib json; do
    node "$cli" "examples/gb2025.$ext" --standard 2025 --style "$style" --strict > "$out"
    diff -u "examples/gb2025-$style.txt" "$out"
  done
done
printf '\n2025 版的 12 条样例已逐字比对两种输入和两种体制。以下三条由引用清单选出。\n'
printf 'std\ndata\npp\n' | node "$cli" examples/gb2025.json --standard 2025 --order - --strict

printf '\n分章辅助文件与手工引用清单的结果应相同\n'
node "$cli" examples/conference.bib examples/chapters.json --aux examples/thesis.aux --aux examples/chapter.aux --strict > "$out"
diff -u examples/ordered.txt "$out"
printf '分章顺序校验通过。以下用两篇真实书目核对版本差异。\n'
node "$cli" examples/verified.bib --compare

printf '\n复核预印本版本、数据集年份和 DOI。两种输入应给出相同书目。\n'
for style in author-year numeric; do
  for ext in bib json; do
    node "$cli" "examples/research.$ext" --standard 2025 --style "$style" --strict > "$out"
    diff -u "examples/research-$style.txt" "$out"
  done
done
cat "$out"

printf '\n在两校样例中，四条记录换版后应保留编号。\n'
node "$cli" examples/verified.bib examples/chapters.json --order examples/university/keys.txt --compare
printf '\n独立核对 biblatex 分区 1，只保留 river 和 paper-b。\n'
node "$cli" examples/verified.bib examples/chapters.json examples/conference.bib --aux examples/biblatex/sections.aux --refsection 1 --strict > "$out"
head -n 2 examples/ordered.txt | diff -u - "$out"
cat "$out"

printf '\n同年两本书按题名排序，正文先引用 Water maps，书目仍先列 River maps。\n'
node "$cli" examples/verified.bib examples/chapters.json examples/biblatex/peers.bib --order examples/biblatex/author-year.keys --standard 2025 --style author-year --format biblatex --strict > "$out"
grep -F 'usera = {Doe J, 2024a. River maps[M]' "$out"
grep -F 'usera = {Doe J, 2024b. Water maps[M]' "$out"

printf '\n同一水系图集在方法章需要后缀，在结果章独立引用时无需后缀。\n'
node "$cli" examples/verified.bib examples/chapters.json examples/biblatex/peers.bib --aux examples/thesis/citations.aux --refsection all --strict --standard 2025 --style author-year --format biblatex -o "$demo/refs"
cat "$demo/refs/index.json"
grep -F 'usera = {Doe J, 2024b. Water maps[M]' "$demo/refs/section-1.bib"
grep -F 'usera = {Doe J, 2024. Water maps[M]' "$demo/refs/section-2.bib"
test "$(grep -c '^@misc{' "$demo/refs/section-3.bib")" -eq 2
