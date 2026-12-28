<!--
PR title: conventional commit format in plain English, lowercase after the colon
Examples: feat(doc): ..., fix(vault): ..., docs: ...
Tone: direct, plain words, concrete numbers, explicit limits, zero marketing fluff.
-->

## ELI5

<!-- 2–4 plain-English sentences explaining what used to happen and what happens now. -->

## Summary

<!-- One-sentence overview. Add `Closes #<issue>` when applicable. -->

| Old behaviour | New behaviour |
|---|---|
|  |  |

- **Key choice or invariant.** Plain explanation of why, security/sandbox boundaries, and limits.

| Before | After |
|---|---|
|  |  |

| Area | Lines added | Lines removed |
|---|---|---|
| Production code | 0 | 0 |
| Docs / scripts / config | 0 | 0 |
| Production + docs subtotal | 0 | 0 |
| Tests (`*_tests.blood`, +0 new test cases) | 0 | 0 |
| Total | 0 | 0 |

## Tests

- Verification gate (`blood check && blood lint && blood test && blood build bm.app.main`):
  - `blood check`:
  - `blood lint`:
  - `blood test`:
  - `blood build bm.app.main`:
- UI changes (headless PNG render / screenshots, if applicable):
- Hygiene check (no secrets, no local machine paths, no build artifacts or temp PNGs):

**Not proven yet:** <!-- Name anything only verifiable interactively after merge or install. -->
