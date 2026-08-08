# Changelog

## Unreleased

## 0.1.0

Initial release.

- `texplain <file.tex>` CLI: strips LaTeX to plain text on stdout, one output line per input line
- Library API: `strip` (whole document, infallible, newline-terminated), `strip_reader`, `strip_line` (one line, syntax only), and the `is_remnant` predicate
- Command handling: unwraps formatting commands, drops `\cite`, `\ref`, `\label`, `\url`, `\includegraphics`, `\usepackage`, `\hyphenation`, `\verb` and similar along with their arguments
- Math is dropped whole: `$…$`, `$$…$$`, `\(…\)`, `\[…\]`, and the `equation`/`eqnarray`/`align`/`cases`/`matrix` environment families
- Commands that stand for text keep it: `\LaTeX` → `LaTeX`, `\ldots` → `…`, so removing them does not take a word out of the sentence
- Punctuation left stranded by a dropped command is closed up: `See Subsection \ref{x}.` → `See Subsection.`
- Sectioning commands and `\caption` emit a trailing period so headings lint as complete sentences
- Blanks non-prose environments (`equation`, `align`, `tabular`, `lstlisting`, `verbatim`, `figure`, `table`, `thebibliography`, …) while keeping their captions
- Tracks multi-line `\author{…}` and `\title{…}` blocks by brace depth
- Strips `%` comments, resolves shorthand accents (`\"a` → ä), collapses whitespace
- Regex-based cleanup of leftover debris lines (bare dimensions, label keys, package names, file paths), matched as a single `RegexSet`
- No panicking paths: all byte indexing and slicing goes through a checked cursor, and `clippy::indexing_slicing`, `string_slice`, `panic`, `unwrap_used`, and `expect_used` are denied
- `strip_line` returns `Cow`, borrowing lines that need no rewrite
- `examples/vale`: a working Vale setup for LaTeX with a `vale-tex.sh` wrapper and custom rules tuned for IEEE/ACM-style academic prose
