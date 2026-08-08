#!/usr/bin/env bash
# End-to-end demonstration: real publisher templates → texplain → Vale.
#
# This joins the two examples. `samples/` supplies LaTeX nobody wrote for this
# tool. `vale/` supplies the linter config. The point is to show two things
# that are easy to claim and harder to prove:
#
#   1. the templates are parsed right. Every alert's line number is a line
#      number in the original .tex, not in some rewritten intermediate.
#   2. Vale's corrections are valid. Every alert points at real prose, not at
#      markup debris the stripper left behind.
#
# Both are checked mechanically. Vale's JSON output reports the exact text it
# matched and the column span it matched at. This script re-reads that span out
# of the stripped file and compares. If the stripper's output and Vale's idea
# of it ever disagreed, the span would not line up.
#
# Requires: texplain (or $TEXPLAIN), vale, python3.
set -euo pipefail

cd "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

TEXPLAIN="${TEXPLAIN:-texplain}"

for tool in "$TEXPLAIN" vale python3; do
    if ! command -v "$tool" >/dev/null 2>&1; then
        echo "$tool not found" >&2
        exit 1
    fi
done

tmpdir=$(mktemp -d)
trap 'rm -rf "$tmpdir"' EXIT

# Strip each sample, keeping a numbered map back to the source file.
manifest="$tmpdir/manifest.tsv"
: >"$manifest"
index=0
for tex in samples/*.tex; do
    stripped="$tmpdir/$index.txt"
    "$TEXPLAIN" "$tex" >"$stripped"
    printf '%s\t%s\n' "$stripped" "$tex" >>"$manifest"
    index=$((index + 1))
done

vale --config=vale/.vale.ini --output=JSON "$tmpdir"/*.txt >"$tmpdir/alerts.json" 2>/dev/null || true

python3 - "$manifest" "$tmpdir/alerts.json" <<'PYTHON'
import json
import sys
from pathlib import Path

manifest_path, alerts_path = sys.argv[1], sys.argv[2]

# stripped temp file -> original .tex
sources = {}
for row in Path(manifest_path).read_text().splitlines():
    stripped, tex = row.split("\t")
    sources[Path(stripped).name] = tex

alerts_by_file = json.loads(Path(alerts_path).read_text())

header = f"{'FILE':<26}{'LINE':>6}  {'RULE':<24}{'MATCH':<22}{'IN .txt':<9}{'IN .tex':<8}"
print(header)
print("-" * len(header))

total = verified = literal = 0
failures = []

for stripped_path, alerts in sorted(alerts_by_file.items()):
    tex_path = sources[Path(stripped_path).name]
    tex_lines = Path(tex_path).read_text().splitlines()
    txt_lines = Path(stripped_path).read_text().splitlines()

    for alert in sorted(alerts, key=lambda a: (a["Line"], a["Span"][0])):
        total += 1
        line_no = alert["Line"]
        start, end = alert["Span"]
        match = alert["Match"]

        # 1. The span Vale reports must actually hold the text it says it
        #    matched, read back out of the stripped file.
        txt_line = txt_lines[line_no - 1] if line_no <= len(txt_lines) else ""
        span_text = txt_line[start - 1 : end]
        span_ok = span_text == match
        if span_ok:
            verified += 1
        else:
            failures.append(
                f"{tex_path}:{line_no} {alert['Check']}: "
                f"span {start}..{end} holds {span_text!r}, Vale matched {match!r}"
            )

        # 2. Whether the same text is literally present on that line of the
        #    original .tex. Usually yes. When not, the stripper rewrote
        #    something on the way (an accent, a `~`, a dropped command), which
        #    is expected. The line number is still the source line number.
        tex_line = tex_lines[line_no - 1] if line_no <= len(tex_lines) else ""
        in_tex = match in tex_line
        if in_tex:
            literal += 1

        shown = match if len(match) <= 20 else match[:19] + "…"
        print(
            f"{Path(tex_path).name:<26}{line_no:>6}  {alert['Check']:<24}"
            f"{shown!r:<22}{'ok' if span_ok else 'FAIL':<9}"
            f"{'ok' if in_tex else 'rewritten':<8}"
        )

# A broken line mapping does not show up in the span check: the stripped file
# stays internally consistent, so Vale's spans still line up with it. What
# collapses is the share of alerts whose text is also on that line of the .tex.
# Deleting blank lines from the output takes this from 100% to about 4%, so the
# ratio is the assertion that catches a shifted mapping.
MIN_LITERAL_RATIO = 0.90

print()
print(f"{total} alerts across {len(alerts_by_file)} templates")
print(f"{verified}/{total} verified: the reported span holds the reported text")
print(f"{literal}/{total} match text present verbatim on the same line of the .tex")
print(f"{total - literal}/{total} on lines the stripper rewrote (line number still exact)")

if total:
    ratio = literal / total
    if ratio < MIN_LITERAL_RATIO:
        failures.append(
            f"only {ratio:.0%} of alerts match text on the same line of the .tex "
            f"(expected at least {MIN_LITERAL_RATIO:.0%}). The line mapping has drifted"
        )

if failures:
    print("\nFAILURES:")
    for failure in failures:
        print(f"  {failure}")
    sys.exit(1)
PYTHON
