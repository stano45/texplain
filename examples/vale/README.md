# Linting LaTeX prose with Vale

[Vale](https://vale.sh) has no LaTeX scope. Point it at a `.tex` file and it lints your markup: `\cite` keys become spelling errors, `\begin{tabular}` rows become sentence fragments, and the actual prose inside `\textbf{…}` or `\caption{…}` is either missed or mangled.

This directory is a working setup that fixes that. `vale-tex.sh` pipes each `.tex` file through `texplain` into a line-aligned `.txt`, lints the `.txt`, and rewrites the reported paths back to the original `.tex`. Because texplain preserves line numbers exactly, every alert points at the right line of your source.

## Run it

```bash
vale sync          # download the write-good, proselint, and Microsoft packages
./vale-tex.sh sample.tex
```

`sample.tex` deliberately contains violations, so you should see alerts like:

```text
sample.tex:19:19:ai-slop.SloppyChars:Avoid em dashes, en dashes, and semicolons (';')...
sample.tex:20:26:ai-slop.SloppyVocab:Avoid conversational, informal, academic jargon... ('robust')
sample.tex:39:20:ai-slop.SloppyChars:Avoid em dashes, en dashes, and semicolons ('---')...
sample.tex:45:1:ai-slop.SentenceLength:Sentence exceeds 25 words; split with a period.
```

Line 19 of `sample.tex` really is the sentence with the semicolon, and line 39 really is the caption with the em dash. That is the property texplain buys you.

`texplain` is looked up on `$PATH`. To use a local build instead:

```bash
TEXPLAIN=../../target/release/texplain ./vale-tex.sh sample.tex
```

## Wiring it into a project

Copy `.vale.ini`, `styles/`, and `vale-tex.sh` into your repository, then call the script with your source files:

```bash
./vale-tex.sh paper.tex sections/*.tex
```

In CI, install Vale, run `vale sync`, and run the same command. The script exits non-zero when Vale reports an error, so it fails the build on its own.

## What is in here

| File | Purpose |
|------|---------|
| `.vale.ini` | Vale config: which packages to load, and which of their rules to silence |
| `styles/ai-slop/*.yml` | Custom rules (see below) |
| `styles/config/vocabularies/Thesis/accept.txt` | Accept-list of project terms Vale should treat as known |
| `vale-tex.sh` | The strip-and-lint wrapper |
| `sample.tex` | A small LaTeX file with deliberate violations |

### Packages

`write-good`, `proselint`, and `Microsoft`, loaded by `Packages` in `.vale.ini` and fetched by `vale sync`.

All three are listed explicitly because none of them bundles the others. write-good and proselint are standalone style packs with no `.vale.ini` of their own, and Microsoft's config sets `BasedOnStyles = Microsoft` and nothing else. Adding one does not get you the others.

They overlap without being redundant: write-good and proselint both have passive and weasel-word rules, proselint adds repetition and jargon, and Microsoft brings punctuation, sentence length, and vocabulary. Google is the obvious alternative to Microsoft, tuned for API documentation rather than general editorial prose.

### Custom rules

| Rule | Level | What it flags |
|------|-------|---------------|
| `ai-slop.SloppyChars` | error | Em dashes (`—`, `---`), en dashes (`–`, `--`), semicolons |
| `ai-slop.SentenceLength` | warning | Sentences over 25 words |
| `ai-slop.IngAfterComma` | warning | `-ing` subordinate clauses after a comma |
| `ai-slop.SloppyVocab` | warning | Filler, hedges, and LLM-flavoured vocabulary |

### The silenced rules

Most of `.vale.ini` is `X = NO` lines with a reason attached. `write-good` and `Microsoft` are calibrated for tech-marketing and product documentation, and several of their rules are the exact inverse of IEEE/ACM conference house style. `Microsoft.Contractions` *requires* contractions, which IEEE forbids. `Microsoft.We` flags "we present", the canonical CS paper opener. `write-good.Passive` fights the passive voice that systems papers are written in.

If you are not writing an academic paper, start by deleting those overrides and re-adding only the ones that annoy you.

## Tuning

- **Sentence length**: edit `max` in `styles/ai-slop/SentenceLength.yml`.
- **Vocabulary**: add or remove tokens in `styles/ai-slop/SloppyVocab.yml`. The list is opinionated, so treat it as a starting point.
- **False positives on domain terms**: add them to `styles/config/vocabularies/Thesis/accept.txt`, one per line.
- **Noise level**: raise `MinAlertLevel` in `.vale.ini` from `suggestion` to `warning` or `error`.

## Does it hold up on real papers?

`sample.tex` here is a toy with deliberate violations. [`../samples/`](../samples) has the real thing: author templates from IEEE, Springer, and Elsevier, unmodified.

```bash
TEXPLAIN=../../target/release/texplain ./vale-tex.sh ../samples/*.tex
```

[`../verify.sh`](../verify.sh) runs that and then checks each of the 60 alerts against the stripped text it was produced from. All 60 verify, and all 60 flag text that appears character for character on the same line of the original `.tex`. See [../README.md](../README.md).

## Limits

texplain blanks non-prose environments rather than parsing them, so a `\caption` inside a nested float still lints but a sentence that spans a `\begin{equation}` block is seen as two sentences. Column and row counts, offsets within a line, are approximate where a command was removed. Line numbers are always exact.
