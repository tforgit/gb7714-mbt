#!/bin/sh
# Package the committed tree and matching release binary, never the developer's work directory.
set -eu
cd "$(dirname "$0")/.."
if [ -x .tools/moon/bin/moon ]; then
  export MOON_HOME="$PWD/.tools/moon"
  export PATH="$MOON_HOME/bin:$PATH"
fi
git diff --exit-code HEAD -- >/dev/null || { echo "Commit tracked changes before packaging." >&2; exit 1; }
if [ -n "$(git ls-files --others --exclude-standard)" ]; then
  echo "Untracked files found. Review before packaging." >&2
  exit 1
fi
sh scripts/check.sh
root="$PWD"
version=$(node _build/js/release/build/cmd/gb7714/gb7714.js --version | cut -d " " -f 2)
grep -Fxq "version = \"$version\"" moon.mod || { echo "Version mismatch." >&2; exit 1; }
name="gb7714-mbt-$version"
mkdir -p dist
stage=$(mktemp -d "$root/dist/stage.XXXXXXXX")
git archive --prefix="$name/" --format=zip -o "$stage/$name.zip" HEAD
cd "$stage"
unzip -q "$name.zip"
mkdir "$name/bin"
cp "$root/_build/js/release/build/cmd/gb7714/gb7714.js" "$name/bin/gb7714.cjs"
core="${MOON_HOME:-$HOME/.moon}/lib/core"
cp "$core/LICENSE" "$name/bin/MoonBit-core-LICENSE"
cp "$core/NOTICE" "$name/bin/MoonBit-core-NOTICE"
zip -q -X -r "$name.zip" "$name/bin"
unzip -tq "$name.zip"
mv "$name.zip" "$root/dist/"
mv "$name/bin/gb7714.cjs" "$root/dist/"
cp "$name/bin/MoonBit-core-LICENSE" "$name/bin/MoonBit-core-NOTICE" "$root/dist/"
node -e 'require("node:fs").rmSync(process.argv[1], {recursive:true})' "$stage"
cd "$root/dist"
shasum -a 256 "$name.zip" gb7714.cjs > SHA256SUMS
cat SHA256SUMS
