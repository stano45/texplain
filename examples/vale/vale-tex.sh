#!/usr/bin/env bash
# Run Vale on LaTeX files via texplain (strip → tmp .txt → vale → rewrite paths).
#
# Usage: vale-tex.sh file.tex [file.tex ...]
#
# texplain is looked up in $TEXPLAIN, then on $PATH.
# The Vale config used is the .vale.ini next to this script.
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TEXPLAIN="${TEXPLAIN:-texplain}"
VALE_CONFIG="${VALE_CONFIG:-$here/.vale.ini}"

if [[ $# -eq 0 ]]; then
    echo "Usage: vale-tex.sh file.tex [file.tex ...]" >&2
    exit 1
fi

if ! command -v "$TEXPLAIN" >/dev/null 2>&1; then
    echo "texplain not found. Run: cargo install texplain (or set \$TEXPLAIN)" >&2
    exit 1
fi

if ! command -v vale >/dev/null 2>&1; then
    echo "vale not found. See https://vale.sh/docs/install" >&2
    exit 1
fi

tmpdir=$(mktemp -d)
trap 'rm -rf "$tmpdir"' EXIT

# Strip each .tex into a flat, numbered .txt inside $tmpdir. Vale has no LaTeX
# scope, but the stripped file is line-for-line identical to the source, so
# every alert Vale reports on the .txt points at the same line of the .tex.
#
# Numbering rather than mirroring the source path matters: an argument
# containing `..` would otherwise write outside $tmpdir, escaping the cleanup
# trap and leaving stray files behind.
stripped=()
rewrite=()
index=0
for tex in "$@"; do
    out="$tmpdir/$index.txt"
    "$TEXPLAIN" "$tex" >"$out"
    stripped+=("$out")
    # Map the temp path back to the file the user named, so editors and CI
    # annotations link to the real source. `&`, `|` and `\` are escaped
    # because they are active on sed's replacement side.
    rewrite+=(-e "s|$out|$(printf '%s' "$tex" | sed 's/[&|\\]/\\&/g')|g")
    index=$((index + 1))
done

vale_exit=0
vale --config="$VALE_CONFIG" --output=line "${stripped[@]}" 2>&1 |
    sed "${rewrite[@]}" || vale_exit=$?
exit "$vale_exit"
