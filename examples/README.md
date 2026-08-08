# Examples

Two examples that are meant to be read together.

| Directory | What it is |
|-----------|------------|
| [`vale/`](vale) | A working Vale setup for LaTeX: config, custom rules, and the `vale-tex.sh` wrapper |
| [`samples/`](samples) | Author templates from IEEE, Springer, and Elsevier, plus the text texplain produces from them |

`vale/` shows you how to lint LaTeX. `samples/` shows that it works on LaTeX nobody wrote for this tool. [`verify.sh`](verify.sh) runs the whole thing end to end and checks the result.

## The pipeline

```text
   paper.tex          stripped .txt              Vale alerts
  ┌──────────┐       ┌──────────────┐          ┌──────────────┐
  │ \section │       │              │          │              │
  │ {Intro}  │──────▶│ Intro.       │─────────▶│ line 4: ...  │
  │ It's     │texplain│ It's very   │  vale    │ 'very'       │
  │ \emph{v} │       │ ...          │          │              │
  └──────────┘       └──────────────┘          └──────────────┘
    line N      ==       line N        ==         line N
```

The middle stage is normally a temp file you never see. It is checked in under [`samples/stripped/`](samples/stripped) so the transformation is reviewable: you can read exactly what Vale is being shown, and `git diff` will tell you when a change to the stripper alters it.

## Run it

```bash
cd examples
vale sync --config=vale/.vale.ini    # once, to download the Vale packages
./verify.sh
```

With a local build instead of an installed binary:

```bash
TEXPLAIN=../target/release/texplain ./verify.sh
```

## What it proves

Two claims that are easy to make and harder to demonstrate.

**The templates are parsed right.** Every alert's line number is a line number in the original `.tex`. [`samples/check.sh`](samples/check.sh) asserts that the stripped output has exactly as many lines as the source, for all 1,304 lines of template, and that no backslash or brace survives.

**Vale's corrections are valid.** Every alert points at real prose rather than markup debris. Vale's JSON output reports both the text it matched and the column span it matched at. `verify.sh` re-reads that span out of the stripped file and compares. If the stripper's output and Vale's view of it ever drifted apart, the spans would stop lining up.

```text
60 alerts across 2 templates
60/60 verified: the reported span holds the reported text
60/60 match text present verbatim on the same line of the .tex
 0/60 on lines the stripper rewrote (line number still exact)
```

The second-to-last line is the interesting one. Every alert's flagged text appears **character for character on that same line of the original `.tex`**, so a correction can be applied to the source directly, without translating a position back through anything.

That ratio is also the assertion, and it is the one that catches a broken line mapping. The span check alone would not: if the stripper started dropping blank lines, its output would still be internally consistent and every span would still line up. What collapses is the agreement with the source. Deleting blank lines from the output takes the ratio from 60/60 to about 4%, so `verify.sh` fails below its 90% floor. Both failure modes were tested by deliberately breaking the stripper and confirming the scripts go red.

## Worked examples

Each row is one alert, traced from source to stripped text:

| | |
|---|---|
| **`ieee-bare_conf.tex:410`** | `Microsoft.FirstPerson` |
| `.tex` | `I wish you the best of success.` |
| `.txt` | `I wish you the best of success.` |
| alert | Use first person (such as `'I'`) sparingly. |

| | |
|---|---|
| **`springer-llncsdoc.tex:46`** | `proselint.Very` |
| `.tex` | `be limited to very exceptional cases.` |
| `.txt` | `be limited to very exceptional cases.` |
| alert | Remove `'very'`. |

| | |
|---|---|
| **`springer-llncsdoc.tex:48`** | `Microsoft.Wordiness` |
| `.tex` | `In addition to defining the general layout, the \texttt{llncs} document class` |
| `.txt` | `In addition to defining the general layout, the llncs document class` |
| alert | Consider using `'also'` instead of `'In addition'`. |

The third shows the stripper doing its job: `\texttt{llncs}` becomes `llncs`, the sentence stays intact, and the flagged phrase is still at column 1 of line 48.

## What this caught

These templates were not decoration. Auditing the checked-in stripped output against them found seven classes of bad parse, every one of which had been invisible while the intermediate text was a temp file:

| Symptom in the output | Cause |
|-----------------------|-------|
| `This is an example for the symbol $$ tagged` | `$…$` was never handled, so delimiters survived |
| `f(x) = (x+a)(x+b)` as a sentence | `eqnarray` and a dozen other math environments were missing from the blank list |
| `should be given in \|\|.` | `\verb` delimits with an arbitrary character, not braces |
| `produced under using` | `\LaTeX` vanished, taking a word out of the sentence |
| `See Subsection .` | the space in front of a dropped `\ref{…}` was kept |
| `op-tical net-works semi-conduc-tor` | `\hyphenation{…}` was read as prose |
| a line holding only `:` | punctuation stranded by a dropped command |

The last column of `verify.sh` is what made the effect measurable. Before the fixes it read `56/57`. The one mismatch was `\DescribeMacro{envcountsect}All` fusing into `envcountsectAll`. It now reads `60/60`, and there are three more alerts than before because more real prose is visible to the linter.

One judgement call is worth recording. Inline math is dropped rather than reduced to text. Keeping it reads better in isolation, but it feeds notation to rules written for prose: on the thesis this crate was built for, keeping it turned `$-58\,\%$` into a negative-number complaint and `$\{t_1, \ldots, t_N\}$` into two ellipsis complaints. Measured over that corpus, dropping produced 16 alerts, a placeholder token 17 to 19, and keeping the text 21. The extras are artefacts rather than findings. Dropping has its own cost: `word $x$ word` fuses, which can read as a repetition that is not in the source. That is one alert against five.

## Coverage note

Of the three templates, Elsevier's produces **zero** alerts. That is not a bug: `elsarticle-template-num.tex` is almost entirely comments and boilerplate, with only 20 non-blank lines of prose after stripping, and none of it trips a rule. It still earns its place, because it exercises `frontmatter`, `\ead`, and `\affiliation`, and it is the file most likely to catch a stripper regression that produces spurious text where there should be none.
