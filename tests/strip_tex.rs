//! Integration tests: strip a `.tex` fixture and compare against the expected `.txt` artifact.
//!
//! The crate denies `clippy::panic` because a library must not abort its
//! caller's process. A test *is* the caller, and aborting is how it reports
//! failure, so the lint is expected away here. `expect` rather than `allow`:
//! if these panics ever disappear, the attribute becomes an error rather than
//! quietly outliving its purpose.
#![expect(clippy::panic, reason = "a failing test reports by panicking")]

#[cfg(test)]
mod tests {
    /// Resolve a path relative to the `tests/fixtures/` directory.
    fn fixture_path(name: &str) -> std::path::PathBuf {
        let mut p = std::path::PathBuf::from(env!("CARGO_MANIFEST_DIR"));
        p.push("tests");
        p.push("fixtures");
        p.push(name);
        p
    }

    fn read_fixture(path: &std::path::Path) -> String {
        std::fs::read_to_string(path)
            .unwrap_or_else(|e| panic!("cannot read {}: {e}", path.display()))
    }

    fn strip_path(path: &std::path::Path) -> String {
        texplain::strip(&read_fixture(path))
    }

    /// Cap on how many differing lines a failure message lists.
    const MAX_SHOWN_DIFFS: usize = 20;

    fn assert_strip_matches(tex_path: &std::path::Path, expected_path: &std::path::Path) {
        let got = strip_path(tex_path);
        let want = read_fixture(expected_path);

        if got != want {
            let got_lines: Vec<&str> = got.lines().collect();
            let want_lines: Vec<&str> = want.lines().collect();
            let max_lines = got_lines.len().max(want_lines.len());

            let diffs: Vec<String> = (0..max_lines)
                .filter_map(|i| {
                    let got_line = got_lines.get(i).unwrap_or(&"<missing>");
                    let want_line = want_lines.get(i).unwrap_or(&"<missing>");
                    (got_line != want_line)
                        .then(|| format!("  line {}: got {got_line:?}, want {want_line:?}", i + 1))
                })
                .collect();

            // `.get(..n)` rather than `diffs[..n]`: a reporter that panics
            // while reporting is worse than useless.
            let shown = diffs.get(..MAX_SHOWN_DIFFS).unwrap_or(&diffs);

            panic!(
                "stripped output does not match expected\n\
                 got {} lines, want {} lines\n\
                 first differences:\n{}",
                got_lines.len(),
                want_lines.len(),
                shown.join("\n"),
            );
        }
    }

    #[test]
    fn strip_matches_expected() {
        assert_strip_matches(
            &fixture_path("test_strip.tex"),
            &fixture_path("test_strip_expected.txt"),
        );
    }

    /// Line N of the output must be line N of the input, for every input.
    ///
    /// This is the property the whole crate exists to provide: a linter alert
    /// on line N of the stripped text is an alert on line N of the `.tex`.
    #[test]
    fn line_count_is_preserved() {
        let tex_path = fixture_path("test_strip.tex");
        let source = read_fixture(&tex_path);
        assert_eq!(
            texplain::strip(&source).lines().count(),
            source.lines().count(),
            "stripped output must have the same line count as the source"
        );
    }

    /// A blanked environment after a line lacking sentence punctuation must not
    /// shift the following lines.
    ///
    /// `append_trailing_period` used to trim the output buffer and append a
    /// period, deleting the newlines already emitted for the current line. Any
    /// prose after the environment then reported one line too early.
    #[test]
    fn blanked_environment_does_not_shift_lines() {
        let source = "Prose without a period\n\
                      \\begin{equation}\n\
                      x = y\n\
                      \\end{equation}\n\
                      After the equation.\n";
        let got = texplain::strip(source);
        let lines: Vec<&str> = got.lines().collect();

        assert_eq!(lines.len(), 5, "line count must survive the blanked environment");
        assert_eq!(lines.first(), Some(&"Prose without a period."), "sentence break is added");
        assert_eq!(lines.get(4), Some(&"After the equation."), "prose after stays on line 5");
    }

    /// Math environments must be blanked, not fed to the linter as sentences.
    ///
    /// `eqnarray` was missing from the blank list, so `f(x) = (x+a)(x+b)` came
    /// out as prose. A missing entry fails silently, which is why this checks
    /// the whole family rather than one representative.
    #[test]
    fn math_environments_are_blanked() {
        for env in ["equation", "eqnarray", "align", "displaymath", "cases", "pmatrix"] {
            let source = format!("Before.\n\\begin{{{env}}}\nf(x) = x^2\n\\end{{{env}}}\nAfter.\n");
            let got = texplain::strip(&source);
            let lines: Vec<&str> = got.lines().collect();

            assert_eq!(lines.len(), 5, "{env}: line count must be preserved");
            assert_eq!(lines.get(2), Some(&""), "{env}: the formula must be blanked");
            assert_eq!(lines.get(4), Some(&"After."), "{env}: prose after stays on line 5");
        }
    }

    /// Nothing that is not prose may reach the linter.
    #[test]
    fn output_has_no_math_or_markup_delimiters() {
        let source = "Inline $x + y$ and \\verb|code| and \\(a\\) and \\[b\\].\n";
        let got = texplain::strip(source);
        assert!(!got.contains(['$', '|', '{', '}', '\\']), "delimiters leaked into {got:?}");
    }

    /// `strip` must terminate its output, so `lines()` counts it correctly.
    ///
    /// The sample has to be a real sentence: a lone word like `hello` is
    /// remnant-shaped and would be blanked.
    #[test]
    fn output_is_newline_terminated() {
        let prose = "The gate admits the request.";
        assert_eq!(texplain::strip(&format!("{prose}\n")), format!("{prose}\n"));
        assert_eq!(texplain::strip(prose), format!("{prose}\n"), "missing terminator is supplied");
        assert_eq!(texplain::strip(""), "", "empty input stays empty");
    }

    /// The reader-based wrapper must agree with the `&str` entry point.
    #[test]
    fn strip_reader_matches_strip() {
        let source = read_fixture(&fixture_path("test_strip.tex"));
        let via_reader = texplain::strip_reader(source.as_bytes())
            .unwrap_or_else(|e| panic!("reading a slice cannot fail: {e}"));
        assert_eq!(via_reader, texplain::strip(&source));
    }
}
