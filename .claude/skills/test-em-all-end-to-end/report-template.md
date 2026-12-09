<!-- Do not append a trailing period to standalone status or template values
such as "PASS", "FAIL", "INCOMPLETE", "HIGH", "MEDIUM", "LOW", "None", etc. -->

# Report: End-to-end testing

**Date:** {{YYYY-MM-DD}}

**Verdict:** {{PASS, FAIL, or INCOMPLETE}}

**Summary:** {{One or two sentences: package-focused conclusion, confirmed package defects, and important excluded errors or checks.}}

**Scope:** {{Commit and any pre-existing uncommitted changes under test; for a partial retest, identify the previous scope and distinguish carried-forward results from rerun results}}

**Environment:** Host {{OS and version}} / Flutter {{version}} / Dart {{version}} / patrol_cli {{version}} / patrol {{version}} / Xcode {{version, or N/A}}

## Automated suites

| Suite | Command | Target | Exit | Test outcomes | Status | Attribution |
| --- | --- | --- | --- | --- | --- | --- |
| {{Suite}} | {{command without secrets}} | {{target}} | {{exit code}} | {{passed, failed, skipped; retries}} | {{status}} | {{package, environment, infrastructure, or unresolved}} |

## Exploratory coverage

<!-- Track every required browser/build cell, including pre-readiness, before execution.
Use separate rows for each scenario and status; never include blocked or unrun scenarios in a `PASS` row.
Include primary reload-after-destroy, Chrome reload-after-error, and offstage invisible checks.
Mark user-reported results, including the exact build, runtime marker, event, and control state.
Semantic controller-button clicks do not prove physical hit-testing through a challenge overlay. -->

| Platform | Target | Build | Scenarios covered | Scenarios not covered | Status |
| --- | --- | --- | --- | --- | --- |
| {{Android, iOS, or web}} | {{Device or exact browser/engine and version; Android WebView provider and version}} | {{debug or release; JS, default fallback, or opt-in Wasm with execution evidence}} | {{Core flows and edge cases exercised}} | {{Required scenarios not run, blocked, or N/A, with reasons; or None}} | {{status}} |

## Findings

<!-- If there are no findings or excluded errors, write "None" instead of a table. -->
<!-- Severity describes the impact of the observed behavior, independently of whether it is attributable to the package. -->

| # | Severity | Target(s) | Scenario | Expected | Actual | Evidence | Cause | Verdict impact |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| {{n}} | {{HIGH, MEDIUM, or LOW}} | {{Affected targets}} | {{Steps}} | {{Expected behavior and source}} | {{Observed behavior; deterministic or flaky}} | {{Redacted log excerpt or screenshot path}} | {{package, example app, test infrastructure, environment, external service, or unresolved}} | {{FAIL – confirmed package defect / Excluded – reason / INCOMPLETE – required check remains BLOCKED or UNCLEAR}} |

## Previous findings

<!-- Include this section only if a previous report was provided. -->

| Previous # | Finding | Now | Evidence |
| --- | --- | --- | --- |
| {{n}} | {{Short description}} | {{Persists, Gone, Changed – how, or NOT RUN/BLOCKED/UNCLEAR – why}} | {{Targets retested and result}} |

## Limitations

<!-- If there are no limitations, write "None" instead of a list. -->

- {{Required checks marked `UNCLEAR`, `BLOCKED`, or `NOT RUN`, with reasons. Distinguish an expected JS fallback from a missing required Wasm result.}}
- {{Optional checks not run or not passing, with reasons}}
- {{Other environment or service limitations}}

## Temporary changes

<!-- If no changes were made, write "None" instead of a list. -->

- {{Snapshot edits, devices, downloads, and settings: what was removed or restored, and what remains and why}}

## Status definitions

- `PASS` – Expected behavior was verified.
- `FAIL` – A defect in the Flutter package itself was confirmed.
- `UNCLEAR` – The check ran, but expected behavior or attribution to a package defect could not be established.
- `BLOCKED` – An issue outside the package prevented verification.
- `NOT RUN` – The check was not executed.
- `N/A – reason` – The check does not apply to the target.

## Verdict definitions

Optional checks affect the verdict only when they confirm a package defect.

- `PASS` – Every required check is `PASS` or `N/A`, and no package defect within this package's control was confirmed.
- `FAIL` – At least one package defect within this package's control was confirmed, by any check, optional ones included.
- `INCOMPLETE` – No package defect was confirmed, but at least one required check is `UNCLEAR`, `BLOCKED`, or `NOT RUN`.

<!-- Add a button or link labeled "Save the report" that lets the user save the report as a Markdown file named "<skill-name>-report.md". -->
