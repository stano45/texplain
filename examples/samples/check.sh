#!/usr/bin/env bash
# Run texplain over the sample templates and check its invariants:
#
#   1. line count is preserved exactly (the 1:1 mapping)
#   2. no backslash or brace survives into the output
#   3. the output still matches the checked-in stripped/*.txt
#
# These are real publisher templates, so they exercise constructs no
# hand-written fixture covers. Exits non-zero if any invariant breaks.
#
# Pass --update to regenerate stripped/*.txt after an intentional change.
set -euo pipefail

cd "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

TEXPLAIN="${TEXPLAIN:-texplain}"
if ! command -v "$TEXPLAIN" >/dev/null 2>&1; then
    echo "texplain not found. Run: cargo install texplain (or set \$TEXPLAIN)" >&2
    exit 1
fi

update=0
if [[ "${1:-}" == "--update" ]]; then
    update=1
fi

status=0
mkdir -p stripped
printf '%-28s %7s %7s %7s %7s %9s\n' FILE SOURCE OUTPUT LINES MARKUP UNCHANGED

# A temp file, not `$(...)`: command substitution strips trailing newlines,
# which is precisely the blank trailing lines this script has to count.
actual=$(mktemp)
trap 'rm -f "$actual"' EXIT

for tex in *.tex; do
    golden="stripped/${tex%.tex}.txt"
    "$TEXPLAIN" "$tex" >"$actual"

    source_lines=$(wc -l <"$tex" | tr -d ' ')
    output_lines=$(wc -l <"$actual" | tr -d ' ')

    if [[ "$source_lines" == "$output_lines" ]]; then
        lines_verdict="ok"
    else
        lines_verdict="FAIL"
        status=1
    fi

    # No backslash or brace may survive stripping.
    leaked=$(grep -c '[\\{}]' "$actual" || true)
    if [[ "$leaked" -eq 0 ]]; then
        markup_verdict="ok"
    else
        markup_verdict="FAIL"
        status=1
    fi

    # The checked-in .txt is the reviewable record of what texplain emits.
    # Any diff here is a behaviour change that belongs in a commit, not a
    # surprise.
    if [[ "$update" -eq 1 ]]; then
        cp "$actual" "$golden"
        golden_verdict="written"
    elif [[ ! -f "$golden" ]]; then
        golden_verdict="MISSING"
        status=1
    elif cmp -s "$actual" "$golden"; then
        golden_verdict="ok"
    else
        golden_verdict="FAIL"
        status=1
    fi

    printf '%-28s %7s %7s %7s %7s %9s\n' \
        "$tex" "$source_lines" "$output_lines" \
        "$lines_verdict" "$markup_verdict" "$golden_verdict"
done

if [[ "$status" -ne 0 ]]; then
    echo "invariant violated (run ./check.sh --update if the change was intended)" >&2
fi
exit "$status"
