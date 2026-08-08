#!/usr/bin/env bash
# Re-download the sample templates from upstream.
#
# The files are checked in, so you do not need this to run the examples. It
# exists so the provenance in README.md is executable rather than a claim, and
# so the samples can be refreshed when upstream moves.
set -euo pipefail

cd "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# local name : upstream URL
sources=(
    "ieee-bare_conf.tex       https://mirrors.ctan.org/macros/latex/contrib/IEEEtran/bare_conf.tex"
    "springer-llncsdoc.tex    https://mirrors.ctan.org/macros/latex/contrib/llncs/llncsdoc.tex"
    "elsevier-template-num.tex https://mirrors.ctan.org/macros/latex/contrib/elsarticle/elsarticle-template-num.tex"
)

for entry in "${sources[@]}"; do
    read -r name url <<<"$entry"
    printf '%-28s ' "$name"
    curl -sSfL --max-time 30 -o "$name" "$url"
    echo "$(wc -l <"$name" | tr -d ' ') lines"
done
