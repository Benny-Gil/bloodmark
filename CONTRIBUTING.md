# Contributing to Bloodmark

Thanks for contributing to Bloodmark. This guide covers local setup, workspace boundaries, verification checks, and pull request format. See [ARCHITECTURE.md](ARCHITECTURE.md) for package contracts and known Blood 0.0.23 quirks.

## Ways to contribute

- **Bug reports:** include your OS/platform and version, Blood version (`blood --version`), exact reproduction steps, and a screenshot, headless PNG render, or minimal `.md` note that reproduces the problem.
- **Feature proposals:** open an issue before starting large changes or adding a dependency. All packages share `workspace.blood` and `package.lock`.
- **Documentation:** fixes and clarifications to `README.md`, `ARCHITECTURE.md`, `CONTRIBUTING.md`, or the sample notes in `samples/` are welcome.
- **Code pull requests:** keep changes small and focused on one logical task. Open cross-platform work includes **Linux support** — Bloodmark currently targets Apple Silicon macOS 15+ only. Platform-specific code lives in `app/desk.blood` (`/usr/bin/open` and the `ui.WindowHost` clipboard), `app/main.blood` (macOS font names and `/System/Library/Fonts/Supplemental/STIXTwoMath.otf`), and `scripts/bundle-macos.sh`, while `bm.doc`, `bm.diagram`, and `bm.vault` are platform-neutral. See the known limits in [README.md](README.md) for other open areas.

## Local development setup

### Blood toolchain (0.0.23)

`workspace.blood` pins `toolchain: "0.0.23"`. Blood is pre-alpha with no backward-compatibility promise before 1.0, so install [Blood 0.0.23](https://github.com/anomalyco/blood/releases/tag/v0.0.23) specifically. With the standard installer, add it to `PATH`:

```sh
export PATH="$HOME/.blood/bin:$PATH"
blood --version
```

### macOS (Apple Silicon, macOS 15+)

Prerequisites:

- macOS 15 or later on Apple Silicon
- Xcode Command Line Tools 16.3 or later (`xcode-select --install`)
- Blood `0.0.23`

Build, check, test, and run:

```sh
blood check
blood lint
blood test
blood build bm.app.main -o bloodmark
./bloodmark samples
```

During iterative edits, `blood test` is the fastest inner loop. If you change dependencies in any `package.blood`, run `blood pkg lock` once after editing the manifests rather than calling `blood pkg add` repeatedly.

To package the compiled binary and `assets/Bloodmark.icns` into an unsigned local `Bloodmark.app` bundle (installed to `~/Applications/Bloodmark.app` by default):

```sh
./scripts/bundle-macos.sh
open -a Bloodmark
```

Useful flags: `--build` compiles `bm.app.main` first, `--binary <path>` packages an existing binary, `--output <path>` sets the destination `.app` path, and `--icon <path>` overrides the icon. Because the bundle is unsigned (no Developer ID signature or notarization), it is for local use on your own Mac.

### Linux prerequisites (for Linux contributors)

Linux support is open work and has not been wired up yet. Contributors working on Linux need a native Linux host (`x86-64-v3` or `arm64`, glibc 2.27+) with:

- Blood `0.0.23`
- Clang 19+ (`$BLOOD_CC`)
- `wgpu-native` v29
- A Vulkan driver or Lavapipe (for GPU or headless software rendering)
- Development packages for Wayland, XCB, FreeType, HarfBuzz, and Fontconfig

Keep existing macOS builds and `./scripts/bundle-macos.sh` working when adding Linux support.

## Workspace layout

Bloodmark is a Blood workspace with four packages declared in `workspace.blood`:

| Package | Folder | Job | Host access |
|---|---|---|---|
| `bm.doc` | `doc/` | Parses Markdown and Obsidian syntax into `Doc` | none (`caps: []`) |
| `bm.diagram` | `diagram/` | Lays out Mermaid, syntax-highlighted code, and LaTeX math as plain geometry | none (`caps: []`) |
| `bm.vault` | `vault/` | Scans, searches, loads, saves, and polls notes | `[.Env, .Fs]` |
| `bm.app` | `app/` | Draws the window and owns application state | all, through `bm.app.main` |

Supporting directories:

- `samples/` — example vault notes (`welcome.md`, `architecture.md`)
- `scripts/` — `bundle-macos.sh` for local unsigned macOS bundling
- `assets/` — `Bloodmark.icns` app icon
- `docs/` — `logo.png` and `demo.gif` used in `README.md`

Key boundaries and rules (see [ARCHITECTURE.md](ARCHITECTURE.md) for full details):

- `bm.doc`, `bm.diagram`, and `bm.vault` do not depend on each other; only `bm.app` depends on the other three.
- Keep a change inside one package folder when you can.
- Keep the public signatures documented in [ARCHITECTURE.md](ARCHITECTURE.md). If you must change one, update `app/` and `ARCHITECTURE.md` in the same commit.
- Open an issue before adding a dependency (`workspace.blood` and `package.lock` are shared). In Blood `0.0.23`, `allow_ffi: true` must appear on every `Dep` in a chain that uses FFI, and `caps` on a workspace `Dep` must cover what the member declares.
- Put new tests in a `*_tests.blood` file inside the package folder (`doc/doc_tests.blood`, `diagram/diagram_tests.blood`, `vault/vault_tests.blood`, `app/app_tests.blood`, `app/editor_tests.blood`).
- Keep `draw` free of disk I/O and keep `app/state.blood`'s `on` limited to `std.sys.Fs` and `Desk`, so UI tests continue running against `ui.Scene` and `std.sys.MemFs`.

## Required verification gate

Run the full gate before opening or updating a pull request:

```sh
blood check
blood lint
blood test
blood build bm.app.main -o /tmp/bloodmark-smoke
```

All four must pass:

- `blood check` exits `0`.
- `blood lint` exits `0` with **0 findings**.
- `blood test` exits `0` with **0 failures** (add tests for behavioral changes).
- `blood build bm.app.main` succeeds. Remove temporary binaries such as `/tmp/bloodmark-smoke` afterward, or build to `./bloodmark` (which is gitignored).

### Headless PNG inspection for UI changes

For any change affecting layout, rendering, colors, fonts, or interaction visuals, render offscreen frames and inspect the PNG output before opening the PR:

```sh
/tmp/bloodmark-smoke samples --headless-render /tmp/bloodmark.png --frames 5
```

Check the relevant `--mode edit|split|preview` and `--theme dark|light` combinations, include Before/After screenshots in the PR, and remove temporary PNG files afterward.

## Pull request guidelines

- Keep pull requests small and focused on one logical change.
- **Title format:** use a conventional commit prefix in plain English, lowercase after the colon — for example `feat(doc): ...`, `fix(vault): ...`, or `docs: ...`.
- **Tone:** direct, plain words, concrete numbers, explicit limits, no marketing fluff.
- **Body format:** GitHub pre-populates [`.github/pull_request_template.md`](.github/pull_request_template.md) with:
  1. `## ELI5` — 2–4 plain-English sentences explaining what used to happen and what happens now.
  2. `## Summary` — a one-sentence overview (`Closes #<issue>` when applicable), followed by:
     - an **Old vs New table** (`| Old behaviour | New behaviour |`)
     - **bold-lead bullet points** explaining key choices, invariants, security/sandbox boundaries, and explicit limits
     - a **Before / After evidence table** (`| Before | After |`) with screenshots for UI changes or concrete command/behavior comparisons
     - a **Lines changed table** (`| Area | Lines added | Lines removed |`) separating production code from tests and reporting the new test case count
  3. `## Tests` — exact test files and case counts, exact verification commands and outputs, and an explicit `**Not proven yet:**` line naming anything only verifiable interactively after merge or install.
- **Review and merge:** open the pull request ready for review. A maintainer reviews and merges all pull requests.

## Code and privacy hygiene

- **License:** all contributions are licensed under the [MIT License](LICENSE).
- **No secrets:** never commit API keys, tokens, credentials, certificates, or private keys.
- **No local machine paths:** never include absolute local home-directory paths containing your username (on macOS or Linux) in code, tests, docs, scripts, or PR descriptions. Use repo-relative paths, `~`, or `$HOME`, and audit before committing (for example `git grep "$HOME"`).
- **No build artifacts or temp files:** do not commit compiled binaries (`bloodmark`, `*.o`, `/target/`), `.blood/` store files, local `.app` bundles, or temporary PNG renders.
