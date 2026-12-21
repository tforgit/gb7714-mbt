#!/bin/sh
# Package the committed tree and matching release binary, never the developer's work directory.
set -eu
export TZ=UTC
umask 022
cd "$(dirname "$0")/.."
if [ -x .tools/moon/bin/moon ]; then
  export MOON_HOME="$PWD/.tools/moon"
  export PATH="$MOON_HOME/bin:$PATH"
fi
commit=$(git rev-parse HEAD)
git diff --exit-code "$commit" -- >/dev/null || { echo "Commit tracked changes before packaging." >&2; exit 1; }
if [ -n "$(git ls-files --others --exclude-standard)" ]; then
  echo "Untracked files found. Review before packaging." >&2
  exit 1
fi
node scripts/check-paths.mjs
sh scripts/check.sh
root="$PWD"
version=$(node _build/js/release/build/cmd/gb7714/gb7714.js --version | cut -d " " -f 2)
grep -Fxq "version = \"$version\"" moon.mod || { echo "Version mismatch." >&2; exit 1; }
name="gb7714-mbt-$version"
mkdir -p dist
test "$commit" = "$(git rev-parse HEAD)" && git diff --exit-code "$commit" -- >/dev/null || {
  echo "Working tree changed during checks." >&2
  exit 1
}
stamp=$(git show -s --format=%ct "$commit")
stage=$(mktemp -d "$root/dist/stage.XXXXXXXX")
git archive --prefix="$name/" --format=zip -o "$stage/$name.zip" "$commit"
cd "$stage"
unzip -q "$name.zip"
mkdir "$name/bin"
cp "$root/_build/js/release/build/cmd/gb7714/gb7714.js" "$name/bin/gb7714.cjs"
core="${MOON_HOME:-$HOME/.moon}/lib/core"
cp "$core/LICENSE" "$name/bin/MoonBit-core-LICENSE"
cp "$core/NOTICE" "$name/bin/MoonBit-core-NOTICE"
# Use the same timestamp and permissions on every rebuild of this commit.
set -- "$name/bin/gb7714.cjs" "$name/bin/MoonBit-core-LICENSE" "$name/bin/MoonBit-core-NOTICE"
node -e '
  const fs = require("node:fs")
  const stamp = Number(process.argv[1])
  for (const file of process.argv.slice(2)) {
    fs.chmodSync(file, 0o644)
    fs.utimesSync(file, stamp, stamp)
  }
' "$stamp" "$@"
zip -q -X "$name.zip" "$@"
unzip -tq "$name.zip"
mv "$name.zip" "$root/dist/"
mv "$name/bin/gb7714.cjs" "$root/dist/"
cp "$name/bin/MoonBit-core-LICENSE" "$name/bin/MoonBit-core-NOTICE" "$root/dist/"
node -e 'require("node:fs").rmSync(process.argv[1], {recursive:true})' "$stage"
cd "$root/dist"
shasum -a 256 "$name.zip" gb7714.cjs > SHA256SUMS
cat SHA256SUMS
