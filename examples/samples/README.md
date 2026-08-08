# Real-world LaTeX samples

Author templates from the three largest academic publishers, used to exercise texplain against LaTeX that nobody wrote for its benefit.

| File | Class | Publisher | Lines | License |
|------|-------|-----------|-------|---------|
| `ieee-bare_conf.tex` | `IEEEtran` | IEEE (conference proceedings) | 576 | LPPL 1.3 |
| `springer-llncsdoc.tex` | `llncs` | Springer (Lecture Notes in Computer Science) | 442 | CC BY 4.0 |
| `elsevier-template-num.tex` | `elsarticle` | Elsevier (journals) | 286 | LPPL 1.3 |

All three are redistributed unmodified, with their original headers intact. `Cargo.toml` excludes `/examples`, so they are not part of the published crate.

Fetched from CTAN on 2026-08-08. `./fetch.sh` re-downloads them from the URLs below, so the provenance is executable rather than a claim:

- <https://mirrors.ctan.org/macros/latex/contrib/IEEEtran/bare_conf.tex>
- <https://mirrors.ctan.org/macros/latex/contrib/llncs/llncsdoc.tex>
- <https://mirrors.ctan.org/macros/latex/contrib/elsarticle/elsarticle-template-num.tex>

ACM's `acmart` would be the obvious fourth. Its samples ship only as PDFs plus a `samples.dtx` that has to be run through `docstrip` to produce `.tex`, so there is nothing to download directly.

## The stripped output

[`stripped/`](stripped) holds what texplain produces from each template, checked in beside the source:

| Source | Stripped |
|--------|----------|
| `ieee-bare_conf.tex` | [`stripped/ieee-bare_conf.txt`](stripped/ieee-bare_conf.txt) |
| `springer-llncsdoc.tex` | [`stripped/springer-llncsdoc.txt`](stripped/springer-llncsdoc.txt) |
| `elsevier-template-num.tex` | [`stripped/elsevier-template-num.txt`](stripped/elsevier-template-num.txt) |

In normal use this is a temp file you never see. Keeping it in the repo makes the transformation reviewable, since you can open the two side by side at any line number and they correspond. It also turns it into a golden-file test: a change to the stripper that alters the output shows up as a `git diff` rather than a surprise.

Open `ieee-bare_conf.tex` and `stripped/ieee-bare_conf.txt` at line 406 and you get the source line and its stripped form:

```latex
for IEEE conference papers produced under \LaTeX\ using
```
```text
for IEEE conference papers produced under LaTeX using
```

Note how much of both files is blank. That is the design working: 561 of the 576 lines in the IEEE template are preamble, comments, or markup, and they come back empty rather than deleted.

## Check

```bash
./check.sh
```

Runs texplain over every sample and asserts three invariants:

1. **Line count is preserved exactly.** This is the property the crate exists for.
2. **No backslash or brace survives.** Anything that leaks is markup the stripper failed to handle.
3. **The output still matches `stripped/`.** Behaviour changes have to be committed deliberately.

```text
FILE                          SOURCE  OUTPUT   LINES  MARKUP UNCHANGED
elsevier-template-num.tex        286     286      ok      ok        ok
ieee-bare_conf.tex               576     576      ok      ok        ok
springer-llncsdoc.tex            442     442      ok      ok        ok
```

Set `TEXPLAIN` to use a local build instead of one on `$PATH`:

```bash
TEXPLAIN=../../target/release/texplain ./check.sh
```

After an intentional change to the stripper, regenerate the golden files and review the diff:

```bash
./check.sh --update && git diff stripped/
```

## Why these files are worth keeping

Between them they cover constructs no hand-written fixture would think to include: `\IEEEauthorblockN` author blocks, `\thanks` footnotes inside `\author`, `\begin{IEEEkeywords}`, Elsevier's `frontmatter` with `\ead`/`\affiliation`, Springer's `\institute` and `\email`, `\bibliographystyle` blocks, nested `verbatim`, and multi-line `\title{…}` spanning a brace group.

That last one is a good illustration. In `springer-llncsdoc.tex` the title spans two lines:

```latex
13  \title{Instructions for Using Springer's \texttt{llncs} Class for
14  Computer Science Proceedings Papers}
```

Both come back blank, and line 89 of the output is still line 89 of the source. A stripper that dropped the two title lines instead of blanking them would shift every subsequent alert by two.

## Linting them

The samples double as input for the Vale setup next door:

```bash
cd ../vale
TEXPLAIN=../../target/release/texplain ./vale-tex.sh ../samples/*.tex
```

That reports 60 alerts, each pointing at the real source line. For example `ieee-bare_conf.tex:410` for "I wish you the best of success" (first person) and `springer-llncsdoc.tex:46` for "very".

[`../verify.sh`](../verify.sh) runs that same pipeline and then checks every alert mechanically: it re-reads the column span Vale reports out of the stripped file and confirms it holds the text Vale says it matched. See [../README.md](../README.md) for the results and what they demonstrate.
